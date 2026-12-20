import Foundation

/// A strategy for turning what the compiler produced into a value to assert on.
///
/// Outputs are used with
/// ``assertCompilation(_:mode:imports:flags:toolchains:message:record:of:output:swift6_0:swift6_1:swift6_2:swift6_3:swift6_4:swift6_5:xcode26_0:xcode26_1:xcode26_2:xcode26_3:xcode26_4:xcode27_0:xcode27_1:xcode27_2:xcode27_3:fileID:file:function:line:column:)``,
/// which snapshots them inline. The built-in output is ``diagnostics``, which is what
/// ``assertCompilation(mode:imports:flags:toolchains:message:record:of:diagnostics:swift6_0:swift6_1:swift6_2:swift6_3:swift6_4:swift6_5:xcode26_0:xcode26_1:xcode26_2:xcode26_3:xcode26_4:xcode27_0:xcode27_1:xcode27_2:xcode27_3:fileID:file:function:line:column:)``
/// asserts on.
///
/// New outputs can be built from any ``CompilerArtifact``, or by transforming an existing output
/// with ``map(_:)``:
///
/// ```swift
/// extension CompilerOutput where Value == Int {
///   static var warningCount: Self {
///     CompilerOutput<String>.diagnostics.map {
///       $0.components(separatedBy: "╰─ warning:").count - 1
///     }
///   }
/// }
/// ```
public struct CompilerOutput<Value: Sendable>: Sendable {
  /// Reads what the compiler produced into a value.
  public var read: @Sendable (CompilerArtifact) async throws -> Value

  /// Whether ``read`` is also given compilations that failed. Otherwise a failure is an error
  /// that reports the compiler's output.
  var readsFailedCompilations = false

  /// Creates an output.
  ///
  /// - Parameter read: Reads what the compiler produced into a value. It's only called when the
  ///   compiler succeeds.
  public init(read: @escaping @Sendable (CompilerArtifact) async throws -> Value) {
    self.read = read
  }

  /// Transforms this output's value.
  public func map<NewValue>(
    _ transform: @escaping @Sendable (Value) throws -> NewValue
  ) -> CompilerOutput<NewValue> {
    var output = CompilerOutput<NewValue> { [read] in
      try transform(await read($0))
    }
    output.readsFailedCompilations = readsFailedCompilations
    return output
  }
}

extension CompilerOutput where Value == String {
  /// The compiler's errors, warnings, notes, remarks, and fix-its, rendered under the lines of
  /// the source code they point to.
  ///
  /// Diagnostics are read whether or not the code compiles. Code with no diagnostics renders as
  /// an empty string.
  public static var diagnostics: Self {
    var output = Self { artifact in
      let diagnostics = try parseDiagnostics(in: artifact)
      return diagnostics.isEmpty ? "" : render(diagnostics, in: artifact.source)
    }
    output.readsFailedCompilations = true
    return output
  }
}
