import Testing

extension Trait where Self == _CompilationTestTrait {
  /// Configure compilation testing in a suite or test.
  ///
  /// This allows you to override the compilation mode (library or top-level executable), default
  /// imports, and Swift flags to use for each assertion in a test or suite:
  ///
  /// ```swift
  /// @Suite(
  ///   .compilation(
  ///     mode: .main,
  ///     imports: ["MyLibrary"],
  ///     flags: [.languageMode(.v6)]
  ///   )
  /// )
  /// struct FeatureTests {
  ///   // ...
  /// }
  /// ```
  ///
  /// - Parameters:
  ///   - mode: The compilation mode to use, or `nil` to inherit the mode already in scope.
  ///   - imports: Module names to import, appended after any imports already in scope.
  ///   - flags: Flags to pass to the Swift compiler, appended after any flags already in scope.
  ///   - toolchain: The toolchain to compile with, or `nil` to inherit the toolchain already in
  ///     scope.
  ///   - record: The snapshot recording mode, or `nil` to inherit the mode already in scope.
  public static func compilation(
    mode: CompilationMode? = nil,
    imports: [String] = [],
    flags: [SwiftFlag] = [],
    toolchain: Toolchain? = nil,
    record: RecordMode? = nil
  ) -> Self {
    _CompilationTestTrait(
      flags: flags,
      imports: imports,
      mode: mode,
      record: record,
      toolchain: toolchain
    )
  }
}

extension Trait where Self == ConditionTrait {
  /// Enables a test only when a toolchain's compiler version falls in a range.
  ///
  /// Use it for expectations that only hold for some compilers, such as a diagnostic that
  /// changed in a newer release:
  ///
  /// ```swift
  /// @Test(.swiftCompiler(atLeast: "6.5"))
  /// func `missing cases are listed in one note`() async {
  ///   // …
  /// }
  /// ```
  ///
  /// A development compiler counts as the release it leads to, so `6.5-dev` is at least `6.5`.
  /// If the toolchain isn't installed, the test is skipped.
  ///
  /// - Parameters:
  ///   - minimum: The oldest compiler version the test supports, or `nil` for no lower bound.
  ///   - maximum: The compiler version the test stops supporting, or `nil` for no upper bound.
  ///   - toolchain: The toolchain whose compiler to check, or `nil` for the default toolchain.
  public static func swiftCompiler(
    atLeast minimum: CompilerVersion? = nil,
    below maximum: CompilerVersion? = nil,
    toolchain: Toolchain? = nil
  ) -> Self {
    func format(_ version: CompilerVersion) -> String {
      version.patch == 0 ? "\(version.major).\(version.minor)" : "\(version)"
    }
    let bounds = [minimum.map { "≥ \(format($0))" }, maximum.map { "< \(format($0))" }]
      .compactMap { $0 }
    let toolchain = toolchain ?? .default
    let requirement =
      bounds.isEmpty
      ? "an installed Swift compiler" : "a Swift compiler \(bounds.joined(separator: " and "))"
    return .enabled("Requires \(requirement) (\(toolchain.name) toolchain)") {
      do {
        return try await toolchain.version().isIn(atLeast: minimum, below: maximum)
      } catch is ToolchainNotInstalled {
        return false
      }
    }
  }
}

extension Trait where Self == ConditionTrait {
  /// Enables a test only where Xcode is installed: on macOS, with an Xcode, or with one of a
  /// version.
  ///
  /// Use it for tests that compare Xcode versions, so that they're skipped on Linux and Windows,
  /// where there's no Xcode, instead of only warning that each one isn't installed:
  ///
  /// ```swift
  /// @Test(.xcodeInstalled())
  /// func `diagnostics across Xcode versions`() async {
  ///   await assertCompilation {
  ///     // …
  ///   } xcode27_2: {
  ///     // …
  ///   } xcode27_3: {
  ///     // …
  ///   }
  /// }
  /// ```
  ///
  /// The Xcode versions an assertion compares that aren't installed are still skipped one by
  /// one, so a test runs where any Xcode is installed unless it names a version.
  ///
  /// - Parameter version: An Xcode version the test needs, as for ``Toolchain/xcode(_:name:)``,
  ///   or `nil` for any Xcode.
  public static func xcodeInstalled(_ version: String? = nil) -> Self {
    let requirement = version.map { "Xcode \($0)" } ?? "an Xcode"
    return .enabled("Requires \(requirement), which is only on macOS") {
      #if os(macOS)
        if let version {
          return await Toolchain.xcode(version).isInstalled()
        }
        return !installedXcodes().isEmpty
      #else
        return false
      #endif
    }
  }
}

public struct _CompilationTestTrait: SuiteTrait, TestTrait {
  public let isRecursive = true
  let flags: [SwiftFlag]
  let imports: [String]
  let mode: CompilationMode?
  let record: RecordMode?
  let toolchain: Toolchain?
}

extension _CompilationTestTrait: TestScoping {
  public func provideScope(
    for test: Test,
    testCase: Test.Case?,
    performing function: () async throws -> Void
  ) async throws {
    try await withCompilationTesting(
      mode: mode,
      imports: imports,
      flags: flags,
      toolchain: toolchain,
      record: record
    ) {
      try await function()
    }
  }
}
