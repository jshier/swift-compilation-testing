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
/// compilers at once. Each Swift release and Xcode version the library knows has a closure of its
/// own, which also says to compile with it:
///
/// ```swift
/// await assertCompilation {
///   """
///   enum Direction { case north, south }
///   func turn(_ d: Direction) -> Int { switch d { case .north: 1 } }
///   """
/// } swift6_4: {
///   """
///   …
///   ╰─ note: add missing case: '.south'
///   …
///   """
/// } swift6_5: {
///   """
///   …
///   ╰─ note: add missing cases: '.south'
///   …
///   """
/// }
/// ```
///
/// Any other version, such as a patch release, goes in the `diagnostics` snapshot under a marker
/// naming it, which also says to compile with it. Versions with identical diagnostics share a
/// marker, and the two forms can be mixed:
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
/// } swift6_5: {
///   // …
/// }
/// ```
///
/// To record versions for the first time, pass them in `toolchains`: the output of a version
/// with a closure of its own is recorded in that closure, and that of any other under a marker.
/// A toolchain that isn't installed is skipped with a warning, and its closure or marker is kept
/// as recorded. See ``Toolchain`` for more information.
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
///   - toolchains: Toolchains to compile with, besides the versions whose closures are given and
///     those the snapshot's markers name. When all are `nil` or absent, the ambient toolchain is
///     used, and its diagnostics are recorded without a marker.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - expected: An optional closure that returns a previously generated snapshot of the
///     compiler's diagnostics, under a marker for each version, such as `── Swift 6.4.3 ──`, when
///     comparing versions. When omitted, the library will automatically write a snapshot into
///     your test file at the call site of the assertion.
///   - swift6_0: A previously recorded snapshot of the diagnostics of Swift 6.0, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_1: A previously recorded snapshot of the diagnostics of Swift 6.1, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_2: A previously recorded snapshot of the diagnostics of Swift 6.2, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_3: A previously recorded snapshot of the diagnostics of Swift 6.3, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_4: A previously recorded snapshot of the diagnostics of Swift 6.4, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_5: A previously recorded snapshot of the diagnostics of Swift 6.5, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - xcode26_0: A previously recorded snapshot of the diagnostics of Xcode 26.0, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_1: A previously recorded snapshot of the diagnostics of Xcode 26.1, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_2: A previously recorded snapshot of the diagnostics of Xcode 26.2, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_3: A previously recorded snapshot of the diagnostics of Xcode 26.3, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_4: A previously recorded snapshot of the diagnostics of Xcode 26.4, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_0: A previously recorded snapshot of the diagnostics of Xcode 27.0, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_1: A previously recorded snapshot of the diagnostics of Xcode 27.1, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_2: A previously recorded snapshot of the diagnostics of Xcode 27.2, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_3: A previously recorded snapshot of the diagnostics of Xcode 27.3, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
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
  swift6_0: (() -> String)? = nil,
  swift6_1: (() -> String)? = nil,
  swift6_2: (() -> String)? = nil,
  swift6_3: (() -> String)? = nil,
  swift6_4: (() -> String)? = nil,
  swift6_5: (() -> String)? = nil,
  xcode26_0: (() -> String)? = nil,
  xcode26_1: (() -> String)? = nil,
  xcode26_2: (() -> String)? = nil,
  xcode26_3: (() -> String)? = nil,
  xcode26_4: (() -> String)? = nil,
  xcode27_0: (() -> String)? = nil,
  xcode27_1: (() -> String)? = nil,
  xcode27_2: (() -> String)? = nil,
  xcode27_3: (() -> String)? = nil,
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
    versions: [
      swift6_0,
      swift6_1,
      swift6_2,
      swift6_3,
      swift6_4,
      swift6_5,
      xcode26_0,
      xcode26_1,
      xcode26_2,
      xcode26_3,
      xcode26_4,
      xcode27_0,
      xcode27_1,
      xcode27_2,
      xcode27_3,
    ],
    trailingClosureLabel: "diagnostics",
    fileID: fileID,
    file: filePath,
    function: function,
    line: line,
    column: column
  )
}
