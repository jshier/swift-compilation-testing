import Foundation
import Subprocess

#if canImport(System)
  import System
#else
  import SystemPackage
#endif

struct ProcessResult {
  var isSuccess: Bool
  var status: String
  var standardOutput: String
  var standardError: String
}

func runProcess(
  _ executable: Subprocess.Executable,
  _ arguments: [String],
  workingDirectory: URL? = nil
) async throws -> ProcessResult {
  let result = try await Subprocess.run(
    executable,
    arguments: Arguments(arguments),
    workingDirectory: workingDirectory.map { FilePath($0.path) },
    output: .string(limit: .max),
    error: .string(limit: .max)
  )
  return ProcessResult(
    isSuccess: result.terminationStatus.isSuccess,
    status: "\(result.terminationStatus)",
    standardOutput: result.standardOutput,
    standardError: result.standardError
  )
}

struct ToolError: Error, CustomStringConvertible {
  var description: String
}
