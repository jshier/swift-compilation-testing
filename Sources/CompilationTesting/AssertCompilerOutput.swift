import Foundation
import InlineSnapshotTesting
import Testing

/// Asserts that compiling a piece of Swift source code produces an expected output.
///
/// The output is rendered inline into the test file, as with the diagnostics of
/// ``assertCompilation(mode:imports:flags:toolchains:message:record:of:diagnostics:fileID:file:function:line:column:)``,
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
///   - toolchains: The toolchains to compile with, or `nil` for the ambient toolchain. With more
///     than one, each toolchain's output is rendered under a heading with its name, and
///     toolchains with identical output share one.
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
  toolchains: [Toolchain]? = nil,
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
    toolchains: toolchains,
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
  toolchains: [Toolchain]?,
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
  let config = CompilationTesting.config
  let code = code()
  let imports = config.imports + imports
  let source =
    imports.isEmpty
    ? code
    : imports.map { "import \($0)" }.joined(separator: "\n") + "\n\n" + code
  let mode = mode ?? config.mode
  let flags = config.flags + flags
  let toolchains = toolchains ?? [config.toolchain]
  guard !toolchains.isEmpty
  else {
    // _e.g._ `Toolchain.installed(atLeast:)` on a machine with none of them.
    warn(
      "Skipped: no toolchains to compile with.",
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
    return
  }

  let matrix = await renderMatrix(toolchains: toolchains, expected: expected?()) { toolchain in
    try await compile(source, to: output, mode: mode, flags: flags, toolchain: toolchain)
      .description
  }
  for missing in matrix.missing {
    warn(
      "Skipped compiling with the '\(missing.toolchain.name)' toolchain: \(missing.reason)",
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
  }
  guard let actual = matrix.text
  else { return }

  assertInlineSnapshot(
    of: actual,
    as: .lines,
    message: message,
    record: (record ?? config.record).snapshotTestingRecord,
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

/// Renders an output for every toolchain, concurrently.
///
/// With more than one toolchain, each one's output goes under a heading with its name, and
/// toolchains with identical output share a heading, so only differences stand out.
///
/// A toolchain that isn't installed keeps its part of the expected snapshot, so the snapshot
/// neither fails nor loses it. When no toolchain is installed, there's nothing to compare, and
/// the text is `nil`.
private func renderMatrix(
  toolchains: [Toolchain],
  expected: String?,
  render: @escaping @Sendable (Toolchain) async throws -> String
) async -> (text: String?, missing: [ToolchainNotInstalled]) {
  enum Cell {
    case rendered(String)
    case missing(ToolchainNotInstalled)
  }
  let cells = await withTaskGroup(of: (Int, Cell).self) { group in
    for (index, toolchain) in toolchains.enumerated() {
      group.addTask {
        do {
          return (index, .rendered(try await render(toolchain)))
        } catch let error as ToolchainNotInstalled {
          return (index, .missing(error))
        } catch {
          return (index, .rendered("Failed to compile: \(error)"))
        }
      }
    }
    var cells = [Cell?](repeating: nil, count: toolchains.count)
    for await (index, cell) in group { cells[index] = cell }
    return cells.map { $0! }
  }
  let missing = cells.compactMap { if case .missing(let error) = $0 { error } else { nil } }

  guard toolchains.count > 1
  else {
    guard case .rendered(let text) = cells[0] else { return (nil, missing) }
    return (text, missing)
  }
  guard missing.count < toolchains.count else { return (nil, missing) }

  let recorded = expected.map(matrixSections(in:)) ?? [:]
  var groups: [(labels: [String], text: String)] = []
  for (toolchain, cell) in zip(toolchains, cells) {
    let text: String
    switch cell {
    case .rendered(let rendered):
      text = rendered
    case .missing:
      guard let recordedText = recorded[toolchain.name] else { continue }
      text = recordedText
    }
    if let index = groups.firstIndex(where: { $0.text == text }) {
      groups[index].labels.append(toolchain.name)
    } else {
      groups.append(([toolchain.name], text))
    }
  }
  let text =
    groups
    .map { "── \($0.labels.joined(separator: ", ")) ──\n\($0.text)" }
    .joined(separator: "\n")
  return (text, missing)
}

/// The text under each label of a rendered matrix.
private func matrixSections(in snapshot: String) -> [String: String] {
  var sections: [String: String] = [:]
  var labels: [String] = []
  var lines: [Substring] = []
  func flush() {
    for label in labels { sections[label] = lines.joined(separator: "\n") }
  }
  for line in snapshot.split(separator: "\n", omittingEmptySubsequences: false) {
    if line.hasPrefix("── "), line.hasSuffix(" ──"), line.count > 6 {
      flush()
      labels = line.dropFirst(3).dropLast(3).components(separatedBy: ", ")
      lines = []
    } else {
      lines.append(line)
    }
  }
  flush()
  return sections
}

/// Reports something a test should know about but that shouldn't fail it: a warning issue in
/// Swift Testing, and a message on standard error elsewhere.
private func warn(
  _ message: String,
  fileID: StaticString,
  filePath: StaticString,
  line: UInt,
  column: UInt
) {
  #if compiler(>=6.3)
    if Test.current != nil {
      Issue.record(
        Comment(rawValue: message),
        severity: .warning,
        sourceLocation: SourceLocation(
          fileID: "\(fileID)",
          filePath: "\(filePath)",
          line: Int(line),
          column: Int(column)
        )
      )
      return
    }
  #endif
  FileHandle.standardError.write(
    Data("\(filePath):\(line):\(column): warning: \(message)\n".utf8)
  )
}
