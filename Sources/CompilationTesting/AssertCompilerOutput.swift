import Foundation
import InlineSnapshotTesting
import Testing
import XCTest

/// Asserts that compiling a piece of Swift source code produces an expected output.
///
/// The output is rendered inline into the test file, as with the diagnostics of
/// ``assertCompilation(mode:imports:flags:message:record:of:diagnostics:fileID:file:function:line:column:)-34eas``,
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
/// To test with more than one Swift version, give a snapshot per version with
/// ``assertCompilation(_:mode:imports:flags:message:record:of:output:fileID:file:function:line:column:)-7833s``.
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

/// Asserts that compiling a piece of Swift source code with the Swift or Xcode version the
/// tests run with produces an expected output.
///
/// List a snapshot per version, or range of versions, with ``Compiler`` and ``Xcode``, as for
/// diagnostics:
///
/// ```swift
/// await assertCompilation(.diagnostics) {
///   // …
/// } output: {
///   Compiler.v64 {
///     """
///     …
///     """
///   }
///   Compiler.atLeast(.v65) {
///     """
///     …
///     """
///   }
/// }
/// ```
///
/// The code is compiled once, with the compiler the tests run with: `SWIFT_EXEC`, or else the
/// `swiftc` on the `PATH`. Its output is checked against the first snapshot that matches
/// its version, and the other snapshots are left as they are, to be checked when the tests run
/// with their versions. A snapshot without a closure, as in `Compiler("6.6")`, is recorded when
/// the tests run with that version, and if no snapshot matches, the assertion fails. See
/// <doc:Configuration#Swift-versions> for running the tests with other versions.
///
/// - Parameters:
///   - output: What to read from what the compiler produced.
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode. The root default
///     is ``CompilationMode/library``.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler, _e.g._
///     `[.languageMode(.v6)]`, `[.strictConcurrency(.complete)]`, etc. Appended after any
///     ambient flags.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - snapshots: A snapshot per version, built from ``Compiler`` and ``Xcode`` values.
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
  @VersionedSnapshotBuilder output snapshots: () -> VersionedSnapshots,
  fileID: StaticString = #fileID,
  file filePath: StaticString = #filePath,
  function: StaticString = #function,
  line: UInt = #line,
  column: UInt = #column
) async {
  await assertVersionedOutput(
    output,
    mode: mode,
    imports: imports,
    flags: flags,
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

func assertVersionedOutput<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  mode: CompilationMode?,
  imports: [String],
  flags: [SwiftFlag],
  message: String,
  record: RecordMode?,
  of code: () -> String,
  snapshots: VersionedSnapshots,
  fileID: StaticString,
  file filePath: StaticString,
  function: StaticString,
  line: UInt,
  column: UInt
) async {
  func fail(_ message: String) {
    recordFailure(message, fileID: fileID, filePath: filePath, line: line, column: column)
  }
  guard !snapshots.entries.isEmpty
  else {
    fail("No snapshots: list one per version, such as 'Compiler.v64()'.")
    return
  }
  let compiler: HostCompiler
  do {
    compiler = try await HostCompiler.current.value
  } catch {
    fail("Couldn't find the Swift compiler's version: \(error)")
    return
  }
  let actual = await compileAndRender(
    output,
    code: code,
    mode: mode,
    imports: imports,
    flags: flags
  )
  guard let snapshot = snapshots.entries.first(where: { $0.matches(compiler) })
  else {
    fail(
      """
      No snapshot matches \(compiler.description). Add one for its version, such as \
      'Compiler("\(compiler.version.shortDescription)")', to record it, or run the tests with a \
      version that has one. Its output:

      \(actual)
      """
    )
    return
  }
  assertInlineSnapshot(
    of: actual,
    as: .lines,
    message: message,
    record: (record ?? CompilationTesting.config.record).snapshotTestingRecord,
    syntaxDescriptor: InlineSnapshotSyntaxDescriptor(
      trailingClosureLabel: snapshot.description,
      trailingClosureOffset: 0
    ),
    matches: snapshot.expected,
    fileID: snapshot.location.fileID,
    file: snapshot.location.filePath,
    function: function,
    line: snapshot.location.line,
    column: snapshot.location.column
  )
}

/// Fails the current test, in Swift Testing or XCTest.
private func recordFailure(
  _ message: String,
  fileID: StaticString,
  filePath: StaticString,
  line: UInt,
  column: UInt
) {
  if Test.current != nil {
    Issue.record(
      Comment(rawValue: message),
      sourceLocation: SourceLocation(
        fileID: "\(fileID)",
        filePath: "\(filePath)",
        line: Int(line),
        column: Int(column)
      )
    )
  } else {
    XCTFail(message, file: filePath, line: line)
  }
}
