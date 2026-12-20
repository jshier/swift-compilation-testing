import Foundation
import InlineSnapshotTesting

/// Asserts that compiling a piece of Swift source code produces an expected output.
///
/// The output is rendered inline into the test file, as with the diagnostics of
/// ``assertCompilation(mode:imports:flags:message:record:of:diagnostics:fileID:file:function:line:column:)``,
/// which is this assertion with the ``CompilerOutput/diagnostics`` output:
///
/// ```swift
/// await assertCompilation(.diagnostics) {
///   """
///   let x: Int = "one"
///   """
/// } output: {
///   """
///   let x: Int = "one"
///                ˄
///                ╰─ error: cannot convert value of type 'String' to specified type 'Int'
///   """
/// }
/// ```
///
/// Use it with outputs of your own, built from a ``CompilerArtifact`` or by transforming an
/// existing output with ``CompilerOutput/map(_:)``.
///
/// - Parameters:
///   - output: What to read from what the compiler produced.
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler. Appended after any ambient flags.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - expected: An optional closure that returns a previously recorded snapshot of the output.
///   - fileID: The file ID in which failure occurred.
///   - filePath: The file in which failure occurred.
///   - function: The function where the assertion occurs.
///   - line: The line number on which failure occurred.
///   - column: The column on which failure occurred.
public func assertCompilation<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  mode: CompilationMode? = nil,
  imports: [String] = [],
  flags: [SwiftFlag] = [],
  message: @autoclosure () -> String = "",
  record: RecordMode? = nil,
  of code: () -> String,
  output expected: (() -> String)? = nil,
  fileID: StaticString = #fileID,
  file filePath: StaticString = #filePath,
  function: StaticString = #function,
  line: UInt = #line,
  column: UInt = #column
) async {
  await assertOutput(
    output,
    mode: mode,
    imports: imports,
    flags: flags,
    message: message(),
    record: record,
    of: code,
    matches: expected,
    trailingClosureLabel: "output",
    fileID: fileID,
    file: filePath,
    function: function,
    line: line,
    column: column
  )
}

func assertOutput<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  mode: CompilationMode?,
  imports: [String],
  flags: [SwiftFlag],
  message: String,
  record: RecordMode?,
  of code: () -> String,
  matches expected: (() -> String)?,
  trailingClosureLabel: String,
  fileID: StaticString,
  file filePath: StaticString,
  function: StaticString,
  line: UInt,
  column: UInt
) async {
  let actual = await compileAndRender(
    output,
    code: code,
    mode: mode,
    imports: imports,
    flags: flags
  )
  assertInlineSnapshot(
    of: actual,
    as: .lines,
    message: message,
    record: (record ?? CompilationTesting.config.record).snapshotTestingRecord,
    syntaxDescriptor: InlineSnapshotSyntaxDescriptor(
      trailingClosureLabel: trailingClosureLabel,
      trailingClosureOffset: 1
    ),
    matches: expected,
    fileID: fileID,
    file: filePath,
    function: function,
    line: line,
    column: column
  )
}

/// Compiles the code, with its imports, in a mode, with flags, and renders an output of it.
func compileAndRender<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  code: () -> String,
  mode: CompilationMode?,
  imports: [String],
  flags: [SwiftFlag]
) async -> String {
  let config = CompilationTesting.config
  let code = code()
  let imports = config.imports + imports
  let source =
    imports.isEmpty
    ? code
    : imports.map { "import \($0)" }.joined(separator: "\n") + "\n\n" + code
  do {
    return try await compile(
      source,
      to: output,
      mode: mode ?? config.mode,
      flags: config.flags + flags
    )
    .description
  } catch {
    return "Failed to compile: \(error)"
  }
}
