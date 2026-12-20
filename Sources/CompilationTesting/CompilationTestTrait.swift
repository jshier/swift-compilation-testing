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
  ///   - record: The snapshot recording mode, or `nil` to inherit the mode already in scope.
  public static func compilation(
    mode: CompilationMode? = nil,
    imports: [String] = [],
    flags: [SwiftFlag] = [],
    record: RecordMode? = nil
  ) -> Self {
    _CompilationTestTrait(flags: flags, imports: imports, mode: mode, record: record)
  }
}

extension Trait where Self == ConditionTrait {
  /// Enables a test only when the Swift compiler the tests run with has a version in a range.
  ///
  /// Use it for expectations that only hold for some compilers, such as a diagnostic that
  /// changed in a newer release:
  ///
  /// ```swift
  /// @Test(.swiftCompiler(atLeast: .v65))
  /// func `missing cases are listed in one note`() async {
  ///   // …
  /// }
  /// ```
  ///
  /// A development compiler counts as the release it leads to, so `6.5-dev` is at least `6.5`.
  ///
  /// - Parameters:
  ///   - minimum: The oldest compiler version the test supports, _e.g._ `.v65` or `"6.5"`, or
  ///     `nil` for no lower bound.
  ///   - maximum: The compiler version the test stops supporting, or `nil` for no upper bound.
  public static func swiftCompiler(
    atLeast minimum: CompilerVersion? = nil,
    below maximum: CompilerVersion? = nil
  ) -> Self {
    let bounds = [
      minimum.map { "≥ \($0.shortDescription)" }, maximum.map { "< \($0.shortDescription)" },
    ]
    .compactMap { $0 }
    return .enabled("Requires a Swift compiler \(bounds.joined(separator: " and "))") {
      try await HostCompiler.current.value.version.isIn(atLeast: minimum, below: maximum)
    }
  }
}

public struct _CompilationTestTrait: SuiteTrait, TestTrait {
  public let isRecursive = true
  let flags: [SwiftFlag]
  let imports: [String]
  let mode: CompilationMode?
  let record: RecordMode?
}

extension _CompilationTestTrait: TestScoping {
  public func provideScope(
    for test: Test,
    testCase: Test.Case?,
    performing function: () async throws -> Void
  ) async throws {
    try await withCompilationTesting(mode: mode, imports: imports, flags: flags, record: record) {
      try await function()
    }
  }
}
