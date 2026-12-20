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
/// See <doc:Configuration> for more information on configuring how snapshots are recorded.
///
/// - Parameters:
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode. The root default
///     is ``CompilationMode/library``.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler, _e.g._
///     `[.languageMode(.v6)]`, `[.strictConcurrency(.complete)]`, etc. Appended after any
///     ambient flags.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - expected: An optional closure that returns a previously generated snapshot of the
///     compiler's diagnostics. When omitted, the library will automatically write a snapshot into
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
