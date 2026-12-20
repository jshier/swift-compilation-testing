import Foundation

/// What the compiler produced for a snippet: the source it compiled and what it printed.
///
/// A ``CompilerOutput`` reads an artifact into the value an assertion checks.
public struct CompilerArtifact: Sendable {
  /// The toolchain that compiled the source.
  public let toolchain: Toolchain
  /// The source code that was compiled, including any imports added to it.
  public let source: String
  /// What the compiler printed to standard error: its diagnostics.
  public let compilerOutput: String

  /// The location of the compiled source file.
  let sourceURL: URL
  /// Whether the compiler succeeded. Outputs only see failed compilations if they ask to.
  let isSuccess: Bool
  /// The compiler's exit status, for error messages.
  let status: String
}
