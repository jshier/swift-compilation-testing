import Foundation
import InlineSnapshotTesting
import Testing
import XCTest

/// Asserts that compiling a piece of Swift source code produces an expected output.
///
/// The output is rendered inline into the test file, as with the diagnostics of
/// ``assertCompilation(mode:imports:flags:toolchains:message:record:of:diagnostics:fileID:file:function:line:column:)-4fgvx``,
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
/// Versions are compared as in the diagnostics assertion: with markers in the snapshot, or, with
/// ``assertCompilation(_:mode:imports:flags:toolchains:message:record:of:output:fileID:file:function:line:column:)-(_,_,_,_,_,_,_,_,()->VersionedSnapshots,_,_,_,_,_)``,
/// a snapshot per version.
///
/// Use it with outputs of your own, built from a ``CompilerArtifact`` or by transforming an
/// existing output with ``CompilerOutput/map(_:)``.
///
/// - Parameters:
///   - output: What to read from what the compiler produced.
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler. Appended after any ambient flags.
///   - toolchains: The toolchains to compile with, or `nil` for those the snapshot's version
///     markers name. With neither, the ambient toolchain is used, and its output is recorded
///     without a marker.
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

/// Asserts that compiling a piece of Swift source code with each of several Swift or Xcode
/// versions produces an expected output.
///
/// List a snapshot per version, or range of versions, with ``Compiler`` and ``Xcode``, as for diagnostics:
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
///   Compiler(atLeast: "6.5") {
///     """
///     …
///     """
///   }
/// }
/// ```
///
/// - Parameters:
///   - output: What to read from what the compiler produced.
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler. Appended after any ambient flags.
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
public func assertCompilation<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  mode: CompilationMode? = nil,
  imports: [String] = [],
  flags: [SwiftFlag] = [],
  toolchains: [Toolchain]? = nil,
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

/// What every assertion compiles: the code with its imports, in a mode, with flags.
private struct Compilation {
  var source: String
  var mode: CompilationMode
  var flags: [SwiftFlag]

  init(code: () -> String, mode: CompilationMode?, imports: [String], flags: [SwiftFlag]) {
    let config = CompilationTesting.config
    let code = code()
    let imports = config.imports + imports
    self.source =
      imports.isEmpty
      ? code
      : imports.map { "import \($0)" }.joined(separator: "\n") + "\n\n" + code
    self.mode = mode ?? config.mode
    self.flags = config.flags + flags
  }

  func render<Value: CustomStringConvertible>(
    _ output: CompilerOutput<Value>,
    with toolchain: Toolchain
  ) async -> Cell {
    do {
      return .rendered(
        try await compile(source, to: output, mode: mode, flags: flags, toolchain: toolchain)
          .description
      )
    } catch let error as ToolchainNotInstalled {
      return .missing(error)
    } catch {
      return .rendered("Failed to compile: \(error)")
    }
  }
}

private enum Cell: Sendable {
  case rendered(String)
  case missing(ToolchainNotInstalled)
}

private struct Reporter {
  var message: String
  var record: RecordMode?
  var fileID: StaticString
  var filePath: StaticString
  var function: StaticString
  var line: UInt
  var column: UInt

  func warn(_ message: String) {
    CompilationTesting.warn(
      message,
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
  }

  func fail(_ message: String) {
    CompilationTesting.fail(
      message,
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
  }

  func skipped(_ toolchain: Toolchain, _ missing: ToolchainNotInstalled) {
    warn("Skipped compiling with the '\(toolchain.name)' toolchain: \(missing.reason)")
  }

  func assertSnapshot(
    _ actual: String,
    label: String,
    offset: Int,
    matches expected: (() -> String)?,
    at location: VersionedEntry.Location? = nil
  ) {
    assertInlineSnapshot(
      of: actual,
      as: .lines,
      message: message,
      record: (record ?? CompilationTesting.config.record).snapshotTestingRecord,
      syntaxDescriptor: InlineSnapshotSyntaxDescriptor(
        trailingClosureLabel: label,
        trailingClosureOffset: offset
      ),
      matches: expected,
      fileID: location?.fileID ?? fileID,
      file: location?.filePath ?? filePath,
      function: function,
      line: location?.line ?? line,
      column: location?.column ?? column
    )
  }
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
  let compilation = Compilation(code: code, mode: mode, imports: imports, flags: flags)
  let reporter = Reporter(
    message: message,
    record: record,
    fileID: fileID,
    filePath: filePath,
    function: function,
    line: line,
    column: column
  )

  // The toolchains to compile with: those passed, and those the snapshot's version markers
  // name. With neither, the ambient toolchain, unmarked.
  let recordedText = expected?()
  let recorded = recordedText.flatMap(markedSections(in:))
  var compiled: [Toolchain] = toolchains ?? []
  var unknownMarkers: [String] = []
  for marker in recorded?.labels ?? [] where !compiled.contains(where: { $0.name == marker }) {
    if let toolchain = Toolchain(marker: marker) {
      compiled.append(toolchain)
    } else {
      unknownMarkers.append(marker)
    }
  }

  guard toolchains != nil || !compiled.isEmpty || !unknownMarkers.isEmpty
  else {
    let toolchain = CompilationTesting.config.toolchain
    switch await compilation.render(output, with: toolchain) {
    case .rendered(let actual):
      reporter.assertSnapshot(actual, label: trailingClosureLabel, offset: 1, matches: expected)
    case .missing(let missing):
      reporter.skipped(toolchain, missing)
    }
    return
  }
  guard !compiled.isEmpty
  else {
    // _e.g._ `Toolchain.installed(atLeast:)` on a machine with none of them.
    reporter.warn("Skipped: no toolchains to compile with.")
    return
  }

  let cells = await withTaskGroup(of: (Int, Cell).self) { group in
    for (index, toolchain) in compiled.enumerated() {
      group.addTask { (index, await compilation.render(output, with: toolchain)) }
    }
    var cells = [Cell?](repeating: nil, count: compiled.count)
    for await (index, cell) in group { cells[index] = cell }
    return cells.map { $0! }
  }
  var rendered: [String: String] = [:]
  for (toolchain, cell) in zip(compiled, cells) {
    switch cell {
    case .rendered(let text): rendered[toolchain.name] = text
    case .missing(let missing): reporter.skipped(toolchain, missing)
    }
  }
  for marker in unknownMarkers {
    reporter.warn(
      """
      Kept the output under '\(marker)' as recorded: it isn't a version, such as 'Swift 6.4', \
      'Swift 6.4.3', or 'Xcode 27.2', or the name of a toolchain in 'toolchains'.
      """
    )
  }
  guard !rendered.isEmpty else { return }

  // A section per marker, in the recorded order, then new ones. Toolchains that aren't
  // installed, and markers that don't name one, keep their recorded sections.
  var labels = recorded?.labels ?? []
  labels += compiled.map(\.name).filter { !labels.contains($0) }
  var groups: [(labels: [String], text: String)] = []
  for label in labels {
    guard let text = rendered[label] ?? recorded?.sections[label] else { continue }
    if let index = groups.firstIndex(where: { $0.text == text }) {
      groups[index].labels.append(label)
    } else {
      groups.append(([label], text))
    }
  }
  let actual =
    groups
    .map { "── \($0.labels.joined(separator: ", ")) ──\n\($0.text)" }
    .joined(separator: "\n")
  reporter.assertSnapshot(actual, label: trailingClosureLabel, offset: 1, matches: expected)
}

func assertVersionedOutput<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  mode: CompilationMode?,
  imports: [String],
  flags: [SwiftFlag],
  toolchains: [Toolchain]?,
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
  let compilation = Compilation(code: code, mode: mode, imports: imports, flags: flags)
  let reporter = Reporter(
    message: message,
    record: record,
    fileID: fileID,
    filePath: filePath,
    function: function,
    line: line,
    column: column
  )
  let entries = snapshots.entries
  guard !entries.isEmpty
  else {
    reporter.fail("No snapshots: list one per version, such as 'Compiler.v64()'.")
    return
  }

  // The compilers: those passed, else the ambient one, and those the snapshots name.
  let ambient = toolchains == nil ? CompilationTesting.config.toolchain : nil
  var candidates = toolchains ?? [CompilationTesting.config.toolchain]
  for toolchain in entries.compactMap(\.toolchain) where !candidates.contains(toolchain) {
    candidates.append(toolchain)
  }
  let resolutions = await withTaskGroup(of: (Int, Result<Toolchain.Resolved, any Error>).self) {
    group in
    for (index, toolchain) in candidates.enumerated() {
      group.addTask {
        do { return (index, .success(try await toolchain.resolve())) } catch {
          return (index, .failure(error))
        }
      }
    }
    var resolutions = [Result<Toolchain.Resolved, any Error>?](
      repeating: nil, count: candidates.count)
    for await (index, resolution) in group { resolutions[index] = resolution }
    return resolutions.map { $0! }
  }

  // Each compiler once, however many toolchains name it.
  var compilers: [(toolchain: Toolchain, compiler: Toolchain.Resolved?, key: String)] = []
  for (toolchain, resolution) in zip(candidates, resolutions) {
    switch resolution {
    case .success(let compiler):
      let key = compiler.path ?? "toolchain: \(toolchain.name)"
      guard !compilers.contains(where: { $0.key == key }) else { continue }
      compilers.append((toolchain, compiler, key))
    case .failure(let missing as ToolchainNotInstalled):
      reporter.skipped(toolchain, missing)
    case .failure:
      // The compiler can't run: compiling reports why.
      compilers.append((toolchain, nil, "toolchain: \(toolchain.name)"))
    }
  }
  let cells = await withTaskGroup(of: (Int, Cell).self) { group in
    for (index, compiler) in compilers.enumerated() {
      group.addTask { (index, await compilation.render(output, with: compiler.toolchain)) }
    }
    var cells = [Cell?](repeating: nil, count: compilers.count)
    for await (index, cell) in group { cells[index] = cell }
    return cells.map { $0! }
  }

  // Each compiler's output goes to the first snapshot that matches it.
  var matched = [[(name: String, text: String)]](repeating: [], count: entries.count)
  for (compiler, cell) in zip(compilers, cells) {
    let name =
      "'\(compiler.toolchain.name)' (Swift \(compiler.compiler?.version.description ?? "?"))"
    guard case .rendered(let text) = cell else { continue }
    guard let resolved = compiler.compiler,
      let index = entries.firstIndex(where: { $0.matches(resolved) })
    else {
      let message = """
        No snapshot matches the \(name) toolchain. Add one for its version, such as \
        'Compiler("\(compiler.compiler?.version.shortDescription ?? "…")")', to record it.
        """
      if compiler.toolchain == ambient {
        reporter.warn(message)
      } else {
        reporter.fail("\(message)\n\n\(text)")
      }
      continue
    }
    matched[index].append((name, text))
  }

  for (entry, outputs) in zip(entries, matched) {
    guard let first = outputs.first else { continue }
    reporter.assertSnapshot(
      first.text,
      label: entry.description,
      offset: 0,
      matches: entry.expected,
      at: entry.location
    )
    for other in outputs.dropFirst() where other.text != first.text {
      reporter.fail(
        """
        The \(other.name) and \(first.name) toolchains both match '\(entry.description)', but \
        their output differs. Give each a snapshot of its own. The \(other.name) toolchain's:

        \(other.text)
        """
      )
    }
  }
}

/// The text under each version marker of a snapshot, and the markers in order, or `nil` if the
/// snapshot has no markers.
private func markedSections(in snapshot: String) -> (labels: [String], sections: [String: String])?
{
  func labels(_ line: Substring) -> [String]? {
    guard line.hasPrefix("── "), line.hasSuffix(" ──"), line.count > 6 else { return nil }
    return line.dropFirst(3).dropLast(3).components(separatedBy: ", ")
  }
  let lines = snapshot.split(separator: "\n", omittingEmptySubsequences: false)
  guard let first = lines.first, labels(first) != nil else { return nil }
  var order: [String] = []
  var sections: [String: String] = [:]
  var current: [String] = []
  var body: [Substring] = []
  func flush() {
    for label in current { sections[label] = body.joined(separator: "\n") }
  }
  for line in lines {
    if let next = labels(line) {
      flush()
      current = next
      order += next.filter { !order.contains($0) }
      body = []
    } else {
      body.append(line)
    }
  }
  flush()
  return (order, sections)
}

extension CompilationTesting {
  /// Fails the current test, in Swift Testing or XCTest.
  static func fail(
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

  /// Reports something a test should know about but that shouldn't fail it: a warning issue in
  /// Swift Testing, and a message on standard error elsewhere.
  static func warn(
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
}
