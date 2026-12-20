import Foundation

struct CompilerDiagnostic {
  var line: Int
  var column: Int
  var severity: String
  var message: String
  var fixIts: [String] = []
}

/// Reads the diagnostics in the compiler's output that point into the compiled source, or into
/// macro expansions of it.
func parseDiagnostics(in artifact: CompilerArtifact) throws -> [CompilerDiagnostic] {
  let source = artifact.source
  let output = artifact.compilerOutput
  let sourceURL = artifact.sourceURL
  var diagnostics: [CompilerDiagnostic] = []
  let sourceLines = source.components(separatedBy: "\n")
  let sourcePath = sourceURL.resolvingSymlinksInPath().path
  var expansionDiagnostics: [CompilerDiagnostic] = []
  var isReadingFixIt = false
  var isDiagnosticRecorded = false
  for outputLine in output.split(separator: "\n", omittingEmptySubsequences: true) {
    let components = outputLine.split(
      separator: ":",
      maxSplits: 4,
      omittingEmptySubsequences: false
    )
    guard
      components.count == 5,
      let line = Int(components[1]),
      let column = Int(components[2]),
      case let severity = components[3].trimmingCharacters(in: .whitespaces),
      ["error", "warning", "note", "remark"].contains(severity)
    else {
      let line = String(outputLine)
      let sourceLine = diagnostics.last.flatMap { diagnostic -> String? in
        let index = diagnostic.line - 1
        return sourceLines.indices.contains(index) ? sourceLines[index] : nil
      }
      if line.trimmingCharacters(in: .whitespaces).isEmpty {
        isReadingFixIt = false
      } else if line.contains("^") || line.contains("~") {
        isReadingFixIt = isDiagnosticRecorded
      } else if isReadingFixIt,
        line != sourceLine,
        !sourceLines.contains(line.trimmingCharacters(in: .whitespaces))
      {
        diagnostics[diagnostics.count - 1].fixIts.append(line.trimmingCharacters(in: .whitespaces))
        isReadingFixIt = false
      }
      continue
    }
    isReadingFixIt = false
    isDiagnosticRecorded = false
    let file = String(components[0])
    guard
      file.hasSuffix("Source.swift")
        || file.hasSuffix("main.swift")
        || file.contains("/swift-generated-sources/@__swiftmacro")
    else {
      continue
    }
    // TODO: Multiline messages are not currently supported.
    let message = components[4].trimmingCharacters(in: .whitespaces)
    let recordedCount = diagnostics.count
    let isInSource =
      URL(fileURLWithPath: String(components[0])).resolvingSymlinksInPath().path == sourcePath
    let diagnostic = CompilerDiagnostic(
      line: line,
      column: column,
      severity: severity,
      message: message
    )
    if severity == "note", message.contains("in expansion of macro") {
      if isInSource {
        for var expansionDiagnostic in expansionDiagnostics {
          expansionDiagnostic.line = line
          expansionDiagnostic.column = column
          diagnostics.append(expansionDiagnostic)
        }
        expansionDiagnostics.removeAll()
      }
    } else if isInSource {
      diagnostics.append(diagnostic)
    } else if severity == "note" {
      if !expansionDiagnostics.isEmpty {
        expansionDiagnostics.append(diagnostic)
      } else if let last = diagnostics.last {
        diagnostics.append(
          CompilerDiagnostic(
            line: last.line,
            column: last.column,
            severity: severity,
            message: message
          )
        )
      }
    } else {
      expansionDiagnostics.append(diagnostic)
    }
    isDiagnosticRecorded = diagnostics.count > recordedCount
  }
  for var expansionDiagnostic in expansionDiagnostics {
    expansionDiagnostic.line = 1
    expansionDiagnostic.column = 1
    diagnostics.append(expansionDiagnostic)
  }
  guard !diagnostics.isEmpty || artifact.isSuccess
  else {
    throw ToolError(
      description: """
        'swiftc' terminated with status \(artifact.status): …

        \(output)
        """
    )
  }
  return diagnostics
}

func render(_ diagnostics: [CompilerDiagnostic], in source: String) -> String {
  let sourceLines = source.components(separatedBy: "\n")
  var groups: [(line: Int, column: Int, diagnostics: [CompilerDiagnostic])] = []
  for diagnostic in diagnostics {
    if let index = groups.firstIndex(
      where: { $0.line == diagnostic.line && $0.column == diagnostic.column }
    ) {
      groups[index].diagnostics.append(diagnostic)
    } else {
      groups.append((diagnostic.line, diagnostic.column, [diagnostic]))
    }
  }

  var renderedLines: [String] = []
  for (index, sourceLine) in sourceLines.enumerated() {
    renderedLines.append(sourceLine)
    for group in groups where group.line == index + 1 {
      let indent = String(
        sourceLine.prefix(max(0, group.column - 1)).map { $0 == "\t" ? $0 : " " }
      )
      renderedLines.append("\(indent)˄")
      for diagnostic in group.diagnostics {
        renderedLines.append("\(indent)╰─ \(diagnostic.severity): \(diagnostic.message)")
        for fixIt in diagnostic.fixIts {
          renderedLines.append("\(indent)╰─ fix-it: \(fixIt)")
        }
      }
    }
  }
  return renderedLines.joined(separator: "\n")
}
