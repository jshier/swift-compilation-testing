/// Asserts that a given piece of Swift source code emits certain diagnostics when compiled.
///
/// By default, the code is parsed as a library source file and type-checked using the Swift
/// compiler. Any diagnostics produced are rendered inline into the test file as a string:
///
/// ```swift
/// await assertCompilation {
///   """
///   let x = 1
///   let y = x + "!"
///   """
/// } diagnostics: {
///   """
///   let y = x + "!"
///             ˄
///             ╰─ error: binary operator '+' cannot be applied to operands of type 'Int' and 'String'
///             ╰─ note: overloads for '+' exist with these partially matching parameter lists: (Int, Int), (String, String)
///   """
/// }
/// ```
///
/// If the code compiles cleanly, no `diagnostics` closure is required.
///
/// The modules of the package under test are automatically importable, and its macro plugins
/// automatically loaded, so the tool can snapshot the diagnostics your own library produces:
///
/// ```swift
/// await assertCompilation {
///   """
///   import MyLibrary
///   useDeprecatedSymbol()
///   @MyMacro struct Foo {}
///   """
/// }
/// ```
///
/// The code is compiled with the `swiftc` available to the test process. Flags passed to the
/// compiler are customizable:
///
/// ```swift
/// await assertCompilation(
///   flags: [.languageMode(.v5), .warningsAsErrors]
/// ) {
///   """
///   // …
///   """
/// }
/// ```
///
/// Diagnostics change between compiler releases, so the same code can be compiled with several
/// compilers at once. In place of a single snapshot, list one per version with ``Compiler`` and ``Xcode``:
///
/// ```swift
/// await assertCompilation {
///   """
///   enum Direction { case north, south }
///   func turn(_ d: Direction) -> Int { switch d { case .north: 1 } }
///   """
/// } diagnostics: {
///   Compiler.v64 {
///     """
///     …
///     ╰─ note: add missing case: '.south'
///     …
///     """
///   }
///   Compiler(atLeast: "6.5") {
///     """
///     …
///     ╰─ note: add missing cases: '.south'
///     …
///     """
///   }
/// }
/// ```
///
/// A version names a compiler to use as well, while a range holds the output of whichever
/// compilers in it are used. The default toolchain is always used too, unless `toolchains` says
/// otherwise, and each compiler's output is checked against the first snapshot that matches it.
/// Leave out a snapshot's closure, as in `Compiler("6.6")`, to record it.
///
/// Versions can also be compared in a single snapshot, under markers that name them, which
/// say what to compile with too. Versions with identical diagnostics share a marker:
///
/// ```swift
/// await assertCompilation {
///   // …
/// } diagnostics: {
///   """
///   ── Swift 6.4.2, Swift 6.4.3 ──
///   …
///   ── Xcode 27 ──
///   …
///   """
/// }
/// ```
///
/// A toolchain that isn't installed is skipped with a warning, and its snapshot or section is
/// kept as recorded. See ``Toolchain`` for more information.
///
/// See <doc:Configuration> for more information on configuring how snapshots are recorded.
///
/// - Parameters:
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode. The root default
///     is ``CompilationMode/library``.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler, _e.g._
///     `[.languageMode(.v6)]`, `[.strictConcurrency(.complete)]`, etc. Appended after any
///     ambient flags.
///   - toolchains: The toolchains to compile with, or `nil` for those the snapshot's version
///     markers name. With neither, the ambient toolchain is used, and its diagnostics are
///     recorded without a marker.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - expected: An optional closure that returns a previously generated snapshot of the
///     compiler's diagnostics, under a marker for each version, such as `── Swift 6.4.3 ──`, when
///     comparing versions. When omitted, the library will automatically write a snapshot into
///     your test file at the call site of the assertion.
///   - fileID: The file ID in which failure occurred.
///   - filePath: The file in which failure occurred.
///   - function: The function where the assertion occurs.
///   - line: The line number on which failure occurred.
///   - column: The column on which failure occurred.
public func assertCompilation(
  mode: CompilationMode? = nil,
  imports: [String] = [],
  flags: [SwiftFlag] = [],
  toolchains: [Toolchain]? = nil,
  message: @autoclosure () -> String = "",
  record: RecordMode? = nil,
  of code: () -> String,
  diagnostics expected: (() -> String)? = nil,
  fileID: StaticString = #fileID,
  file filePath: StaticString = #filePath,
  function: StaticString = #function,
  line: UInt = #line,
  column: UInt = #column
) async {
  await assertOutput(
    .diagnostics,
    mode: mode,
    imports: imports,
    flags: flags,
    toolchains: toolchains,
    message: message(),
    record: record,
    of: code,
    matches: expected,
    trailingClosureLabel: "diagnostics",
    fileID: fileID,
    file: filePath,
    function: function,
    line: line,
    column: column
  )
}

/// Asserts that a given piece of Swift source code emits certain diagnostics when compiled with
/// each of several Swift or Xcode versions.
///
/// List a snapshot per version, or range of versions, with ``Compiler`` and ``Xcode``:
///
/// ```swift
/// await assertCompilation {
///   """
///   enum Direction { case north, south }
///   func turn(_ d: Direction) -> Int { switch d { case .north: 1 } }
///   """
/// } diagnostics: {
///   Compiler.v64 {
///     """
///     …
///     """
///   }
///   Compiler(atLeast: "6.5") {
///     """
///     …
///     """
///   }
/// }
/// ```
///
/// The compilers used are those the snapshots name with a single version, as in
/// `Compiler.v64` or `Xcode.v27_2`, and the default toolchain, or, in its
/// place, the `toolchains` given. Each compiler's diagnostics are checked against the first
/// snapshot that matches its version. A snapshot without a closure, as in `Compiler("6.6")`,
/// is recorded, and a compiler that isn't installed is skipped with a warning, keeping its
/// snapshot as recorded.
///
/// A compiler that no snapshot matches fails the assertion, unless it's the default toolchain,
/// which only warns: add a snapshot for its version to record it.
///
/// - Parameters:
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode. The root default
///     is ``CompilationMode/library``.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler, _e.g._
///     `[.languageMode(.v6)]`, `[.strictConcurrency(.complete)]`, etc. Appended after any
///     ambient flags.
///   - toolchains: The toolchains to compile with besides those the snapshots name, or `nil` for
///     the ambient toolchain.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - snapshots: A snapshot per version, built from ``Compiler`` and ``Xcode`` values.
///   - fileID: The file ID in which failure occurred.
///   - filePath: The file in which failure occurred.
///   - function: The function where the assertion occurs.
///   - line: The line number on which failure occurred.
///   - column: The column on which failure occurred.
public func assertCompilation(
  mode: CompilationMode? = nil,
  imports: [String] = [],
  flags: [SwiftFlag] = [],
  toolchains: [Toolchain]? = nil,
  message: @autoclosure () -> String = "",
  record: RecordMode? = nil,
  of code: () -> String,
  @VersionedSnapshotBuilder diagnostics snapshots: () -> VersionedSnapshots,
  fileID: StaticString = #fileID,
  file filePath: StaticString = #filePath,
  function: StaticString = #function,
  line: UInt = #line,
  column: UInt = #column
) async {
  await assertVersionedOutput(
    .diagnostics,
    mode: mode,
    imports: imports,
    flags: flags,
    toolchains: toolchains,
    message: message(),
    record: record,
    of: code,
    snapshots: snapshots(),
    fileID: fileID,
    file: filePath,
    function: function,
    line: line,
    column: column
  )
}
