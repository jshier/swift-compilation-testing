import Foundation

/// Compiles a snippet with a toolchain and reads an output from what the compiler produced.
///
/// - Throws: ``ToolchainNotInstalled`` if the toolchain isn't installed; an error if the
///   compiler can't run, or fails and the output doesn't read failed compilations.
func compile<Value>(
  _ source: String,
  to output: CompilerOutput<Value>,
  mode: CompilationMode,
  flags: [SwiftFlag],
  toolchain: Toolchain
) async throws -> Value {
  let compiler = try await toolchain.resolve()
  var arguments = (try moduleSearchFlags.get() + flags).flatMap(\.arguments)
  arguments += await sdkArguments(for: compiler, unlessIn: arguments)

  let temporaryDirectory = URL(fileURLWithPath: NSTemporaryDirectory())
    .appendingPathComponent("swift-compilation-testing")
    .appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(
    at: temporaryDirectory,
    withIntermediateDirectories: true
  )
  defer { try? FileManager.default.removeItem(at: temporaryDirectory) }
  let sourceURL = temporaryDirectory.appendingPathComponent(mode.fileName)
  try source.write(to: sourceURL, atomically: true, encoding: .utf8)
  #if os(macOS)
    try? FileManager.default.createSymbolicLink(
      at: temporaryDirectory.appendingPathComponent("default.profraw"),
      withDestinationURL: URL(fileURLWithPath: "/dev/null")
    )
  #endif

  // Emitting SIL runs SIL's mandatory passes, such as definite initialization and exclusivity
  // checking, which emit diagnostics of their own.
  arguments +=
    mode.flags + [
      "-emit-sil",
      "-o", temporaryDirectory.appendingPathComponent("Source.sil").path,
      "-diagnostic-style", "llvm",
      sourceURL.path,
    ]
  let result = try await runProcess(
    compiler.executable,
    arguments,
    workingDirectory: temporaryDirectory
  )
  if let incompatible = incompatibleModule(in: result.standardError) {
    throw ToolError(
      description: """
        '\(incompatible.module)' was built for the tests by Swift \(incompatible.builtBy), and \
        the '\(toolchain.name)' toolchain's Swift \(compiler.version) compiler can't import it. \
        Code compiled with a toolchain other than the one the tests were built with can only \
        import modules from the SDK and the standard library.
        """
    )
  }
  guard result.isSuccess || output.readsFailedCompilations
  else {
    throw ToolError(
      description: """
        'swiftc' terminated with status \(result.status): …

        \(result.standardError)
        """
    )
  }
  return try await output.read(
    CompilerArtifact(
      toolchain: toolchain,
      source: source,
      compilerOutput: result.standardError,
      sourceURL: sourceURL,
      isSuccess: result.isSuccess,
      status: result.status
    )
  )
}

/// The first module the compiler refused because another compiler built it: one of the
/// package's, when the code is compiled with a different toolchain than the tests were.
private func incompatibleModule(in output: String) -> (module: String, builtBy: String)? {
  // error: module compiled with Swift 6.4.4 cannot be imported by the Swift 6.5 compiler: /…/M.swiftmodule/arm64-apple-macos.swiftmodule
  for line in output.split(separator: "\n") {
    guard let start = line.range(of: "module compiled with Swift "),
      let end = line.range(
        of: " cannot be imported by the Swift ", range: start.upperBound..<line.endIndex)
    else { continue }
    let builtBy = line[start.upperBound..<end.lowerBound]
    let path = line[end.upperBound...].split(separator: " ", maxSplits: 2).dropFirst(2).first ?? ""
    let module =
      path.split(separator: "/")
      .first { $0.hasSuffix(".swiftmodule") }
      .map { String($0.dropLast(".swiftmodule".count)) }
      ?? "A module"
    return (module, String(builtBy))
  }
  return nil
}

/// `-sdk` for the macOS SDK, unless the arguments already choose one.
///
/// A compiler from an Xcode gets that Xcode's SDK, even when the test process runs with another
/// Xcode's `SDKROOT`, because an older compiler can't always read a newer SDK. Other compilers
/// get the `SDKROOT`, or else the selected Xcode's SDK: the `swiftc` in `/usr/bin` finds it itself, but
/// a toolchain's own `swiftc`, such as one from swift.org, doesn't, and without an SDK it can't
/// import Foundation or any other SDK module.
private func sdkArguments(
  for compiler: Toolchain.Resolved,
  unlessIn arguments: [String]
) async -> [String] {
  #if os(macOS)
    guard !arguments.contains("-sdk") else { return [] }
    if let sdk = compiler.sdk { return ["-sdk", sdk] }
    guard ProcessInfo.processInfo.environment["SDKROOT"]?.isEmpty ?? true,
      let path = try? await macOSSDK.value(
        for: "macosx",
        {
          try await runChecked(.name("xcrun"), ["--sdk", "macosx", "--show-sdk-path"])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        }),
      !path.isEmpty
    else { return [] }
    return ["-sdk", path]
  #else
    return []
  #endif
}

#if os(macOS)
  private let macOSSDK = AsyncCache<String, String>()
#endif
