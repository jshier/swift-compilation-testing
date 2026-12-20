import Foundation
import Subprocess

#if canImport(System)
  import System
#else
  import SystemPackage
#endif

/// Compiles a snippet and reads an output from what the compiler produced.
///
/// - Throws: An error if the compiler can't run, or fails and the output doesn't read failed
///   compilations.
func compile<Value>(
  _ source: String,
  to output: CompilerOutput<Value>,
  mode: CompilationMode,
  flags: [SwiftFlag]
) async throws -> Value {
  let flags = (try moduleSearchFlags.get() + flags).flatMap(\.arguments)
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
  let arguments =
    flags + mode.flags + [
      "-emit-sil",
      "-o", temporaryDirectory.appendingPathComponent("main.sil").path,
      "-diagnostic-style", "llvm",
      sourceURL.path,
    ]
  let result = try await runProcess(
    swiftc,
    arguments,
    workingDirectory: temporaryDirectory
  )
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
      source: source,
      compilerOutput: result.standardError,
      sourceURL: sourceURL,
      isSuccess: result.isSuccess,
      status: result.status
    )
  )
}

/// The compiler to run: `SWIFT_EXEC`, or else the `swiftc` on the `PATH`.
var swiftc: Subprocess.Executable {
  ProcessInfo.processInfo.environment["SWIFT_EXEC"]
    .map { .path(FilePath($0)) }
    ?? .name("swiftc")
}
