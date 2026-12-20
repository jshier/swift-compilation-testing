import Foundation
import InlineSnapshotTesting
import Testing

/// Asserts that compiling a piece of Swift source code produces an expected output.
///
/// The output is rendered inline into the test file, as with the diagnostics of
/// ``assertCompilation(mode:imports:flags:toolchains:message:record:of:diagnostics:swift6_0:swift6_1:swift6_2:swift6_3:swift6_4:swift6_5:xcode26_0:xcode26_1:xcode26_2:xcode26_3:xcode26_4:xcode27_0:xcode27_1:xcode27_2:xcode27_3:fileID:file:function:line:column:)``,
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
/// Versions are compared as in the diagnostics assertion: a closure per Swift release or Xcode
/// version the library knows, such as `swift6_5:` or `xcode27_2:`, and markers in the `output`
/// snapshot for any other.
///
/// Use it with outputs of your own, built from a ``CompilerArtifact`` or by transforming an
/// existing output with ``CompilerOutput/map(_:)``.
///
/// - Parameters:
///   - output: What to read from what the compiler produced.
///   - mode: The compilation mode to use, or `nil` to inherit the ambient mode.
///   - imports: Additional module names to import. Appended after any ambient imports.
///   - flags: Additional flags to pass to the Swift compiler. Appended after any ambient flags.
///   - toolchains: Toolchains to compile with, besides the versions whose closures are given and
///     those the snapshot's markers name. When all are `nil` or absent, the ambient toolchain is
///     used, and its output is recorded without a marker.
///   - message: An optional description of the assertion, for inclusion in test results.
///   - record: The snapshot recording mode, or `nil` to inherit the ambient mode.
///   - code: The Swift source code to compile.
///   - expected: An optional closure that returns a previously recorded snapshot of the output.
///   - swift6_0: A previously recorded snapshot of the output of Swift 6.0, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_1: A previously recorded snapshot of the output of Swift 6.1, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_2: A previously recorded snapshot of the output of Swift 6.2, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_3: A previously recorded snapshot of the output of Swift 6.3, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_4: A previously recorded snapshot of the output of Swift 6.4, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - swift6_5: A previously recorded snapshot of the output of Swift 6.5, which
///     also says to compile with it, with ``Toolchain/swift(_:name:)``.
///   - xcode26_0: A previously recorded snapshot of the output of Xcode 26.0, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_1: A previously recorded snapshot of the output of Xcode 26.1, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_2: A previously recorded snapshot of the output of Xcode 26.2, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_3: A previously recorded snapshot of the output of Xcode 26.3, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode26_4: A previously recorded snapshot of the output of Xcode 26.4, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_0: A previously recorded snapshot of the output of Xcode 27.0, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_1: A previously recorded snapshot of the output of Xcode 27.1, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_2: A previously recorded snapshot of the output of Xcode 27.2, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
///   - xcode27_3: A previously recorded snapshot of the output of Xcode 27.3, which
///     also says to compile with it, with ``Toolchain/xcode(_:name:)``.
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
    output,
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
  versions: [(() -> String)?],
  trailingClosureLabel: String,
  fileID: StaticString,
  file filePath: StaticString,
  function: StaticString,
  line: UInt,
  column: UInt
) async {
  precondition(versions.count == libraryVersions.count)
  let config = CompilationTesting.config
  let code = code()
  let imports = config.imports + imports
  let source =
    imports.isEmpty
    ? code
    : imports.map { "import \($0)" }.joined(separator: "\n") + "\n\n" + code
  let mode = mode ?? config.mode
  let flags = config.flags + flags
  func warn(_ message: String) {
    CompilationTesting.warn(
      message,
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
  }
  func assertSnapshot(_ actual: String, label: String, offset: Int, matches: (() -> String)?) {
    assertInlineSnapshot(
      of: actual,
      as: .lines,
      message: message,
      record: (record ?? config.record).snapshotTestingRecord,
      syntaxDescriptor: InlineSnapshotSyntaxDescriptor(
        trailingClosureLabel: label,
        trailingClosureOffset: offset
      ),
      matches: matches,
      fileID: fileID,
      file: filePath,
      function: function,
      line: line,
      column: column
    )
  }

  // The toolchains to compile with: those passed, those the snapshot's version markers name,
  // and those whose version closures are given. With none, the ambient toolchain, unmarked.
  let recordedText = expected?()
  let recorded = recordedText.flatMap(markedSections(in:))
  var compiled: [Toolchain] = []
  func include(_ toolchain: Toolchain) {
    guard !compiled.contains(toolchain) else { return }
    if let label = toolchain.libraryLabel,
      compiled.contains(where: { $0.libraryLabel == label }),
      !(toolchains ?? []).contains(toolchain)
    {
      return
    }
    compiled.append(toolchain)
  }
  toolchains?.forEach(include)
  var unknownMarkers: [String] = []
  for marker in recorded?.labels ?? [] {
    if let toolchain = toolchains?.first(where: { $0.name == marker })
      ?? Toolchain(marker: marker)
    {
      include(toolchain)
    } else {
      unknownMarkers.append(marker)
    }
  }
  for (version, closure) in zip(libraryVersions, versions) where closure != nil {
    include(version.toolchain)
  }

  guard toolchains != nil || !compiled.isEmpty || !unknownMarkers.isEmpty
  else {
    // The ambient toolchain, with no version markers.
    let toolchain = config.toolchain
    switch await render(output, source: source, mode: mode, flags: flags, with: toolchain) {
    case .rendered(let actual):
      assertSnapshot(actual, label: trailingClosureLabel, offset: 1, matches: expected)
    case .missing(let missing):
      warn("Skipped compiling with the '\(toolchain.name)' toolchain: \(missing.reason)")
    }
    return
  }
  guard !compiled.isEmpty || !unknownMarkers.isEmpty
  else {
    // _e.g._ `Toolchain.installed(atLeast:)` on a machine with none of them.
    warn("Skipped: no toolchains to compile with.")
    return
  }

  // Where each toolchain's output goes: a version closure, for the versions with one, unless the
  // snapshot already has a marker for it; otherwise the snapshot, under a marker.
  let markers = Set(recorded?.labels ?? [])
  var rawToolchains: [Toolchain] = []
  var typedToolchains: [String: Toolchain] = [:]
  for toolchain in compiled {
    let label = toolchain.libraryLabel
    let hasClosure =
      label.flatMap { label in libraryVersions.firstIndex { $0.label == label } }
      .map { versions[$0] != nil } ?? false
    if markers.contains(toolchain.name) || label == nil {
      rawToolchains.append(toolchain)
    }
    if let label, typedToolchains[label] == nil,
      hasClosure || !markers.contains(toolchain.name)
    {
      typedToolchains[label] = toolchain
    }
  }

  let cells = await withTaskGroup(of: (Int, Cell).self) { group in
    for (index, toolchain) in compiled.enumerated() {
      group.addTask {
        (
          index,
          await render(output, source: source, mode: mode, flags: flags, with: toolchain)
        )
      }
    }
    var cells = [Cell?](repeating: nil, count: compiled.count)
    for await (index, cell) in group { cells[index] = cell }
    return Dictionary(uniqueKeysWithValues: zip(compiled, cells.map { $0! }))
  }
  for toolchain in compiled {
    if case .missing(let missing) = cells[toolchain] {
      warn("Skipped compiling with the '\(toolchain.name)' toolchain: \(missing.reason)")
    }
  }
  for marker in unknownMarkers {
    warn(
      """
      Kept the output under '\(marker)' as recorded: it isn't a version, such as 'Swift 6.4', \
      'Swift 6.4.3', or 'Xcode 27.2', or the name of a toolchain in 'toolchains'.
      """
    )
  }

  // The snapshot, with a section per version marker. Toolchains that aren't installed, and
  // markers that don't name one, keep their recorded sections.
  var rawIsPresent = recordedText != nil
  if !rawToolchains.isEmpty || !unknownMarkers.isEmpty {
    var sections: [(label: String, text: String?)] = []
    let rawNames = rawToolchains.map(\.name)
    for marker in recorded?.labels ?? [] where !sections.contains(where: { $0.label == marker }) {
      if let toolchain = rawToolchains.first(where: { $0.name == marker }),
        case .rendered(let text) = cells[toolchain]
      {
        sections.append((marker, text))
      } else if rawNames.contains(marker) || unknownMarkers.contains(marker) {
        sections.append((marker, recorded?.sections[marker]))
      }
    }
    for toolchain in rawToolchains where !sections.contains(where: { $0.label == toolchain.name }) {
      if case .rendered(let text) = cells[toolchain] {
        sections.append((toolchain.name, text))
      }
    }
    let compiledAny = rawToolchains.contains {
      if case .rendered = cells[$0] { true } else { false }
    }
    if compiledAny {
      var groups: [(labels: [String], text: String)] = []
      for case (let label, let text?) in sections {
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
      assertSnapshot(actual, label: trailingClosureLabel, offset: 1, matches: expected)
      rawIsPresent = true
    }
  }

  // A closure per version, in the order they're declared, after the snapshot's.
  var offset = rawIsPresent ? 2 : 1
  for (version, closure) in zip(libraryVersions, versions) {
    guard let toolchain = typedToolchains[version.label]
    else {
      if closure != nil { offset += 1 }
      continue
    }
    guard case .rendered(let actual) = cells[toolchain]
    else {
      if closure != nil { offset += 1 }
      continue
    }
    assertSnapshot(actual, label: version.label, offset: offset, matches: closure)
    offset += 1
  }
}

private enum Cell: Sendable {
  case rendered(String)
  case missing(ToolchainNotInstalled)
}

private func render<Value: CustomStringConvertible>(
  _ output: CompilerOutput<Value>,
  source: String,
  mode: CompilationMode,
  flags: [SwiftFlag],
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
