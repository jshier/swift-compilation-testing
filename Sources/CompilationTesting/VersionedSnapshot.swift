/// A snapshot of what Swift compilers of a version, or a range of versions, produce.
///
/// List snapshots for different versions in the trailing closure of `assertCompilation`, in
/// place of a single snapshot, one per line:
///
/// ```swift
/// await assertCompilation {
///   """
///   enum Direction { case north, south }
///   func turn(_ d: Direction) -> Int { switch d { case .north: 1 } }
///   """
/// } diagnostics: {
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
/// A version, such as `Compiler.v64` or `Compiler("6.4.3")`, says to compile with that version,
/// as ``Toolchain/swift(_:name:)`` finds it. A range, such as `Compiler(atLeast: "6.5")`,
/// doesn't name a compiler to use, but holds the output of any compiler in it that's used: the
/// default toolchain's, or those in `toolchains`. Each compiler's output is checked against the
/// first snapshot that matches it, so a snapshot can be written once for every compiler it holds
/// for. To compare the compilers of Xcode versions, use ``Xcode``.
///
/// To record a snapshot, leave out its closure, as in `Compiler("6.6")` or `Compiler.v65()`.
///
/// ## Topics
///
/// ### Versions
///
/// - ``init(_:fileID:file:line:column:matches:)``
/// - ``init(atLeast:below:fileID:file:line:column:matches:)``
///
/// ### Releases
///
/// - ``v60(fileID:file:line:column:matches:)``
/// - ``v61(fileID:file:line:column:matches:)``
/// - ``v62(fileID:file:line:column:matches:)``
/// - ``v63(fileID:file:line:column:matches:)``
/// - ``v64(fileID:file:line:column:matches:)``
/// - ``v65(fileID:file:line:column:matches:)``
public struct Compiler {
  let entry: VersionedEntry

  private init(entry: VersionedEntry) {
    self.entry = entry
  }

  /// A snapshot of what a Swift release or patch produces, compiled with that version.
  ///
  /// - Parameters:
  ///   - version: A release, _e.g._ `"6.4"`, which matches any 6.4.x, or a patch, _e.g._
  ///     `"6.4.3"`, which matches only that.
  ///   - expected: The recorded snapshot, or `nil` to record one.
  ///   - fileID: The file ID of the snapshot, where it's recorded.
  ///   - filePath: The file of the snapshot, where it's recorded.
  ///   - line: The line of the snapshot, where it's recorded.
  ///   - column: The column of the snapshot, where it's recorded.
  public init(
    _ version: CompilerVersion,
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) {
    entry = VersionedEntry(
      .swift(
        major: version.major,
        minor: version.minor,
        patch: version.components >= 3 ? version.patch : nil
      ),
      expected, fileID, filePath, line, column
    )
  }

  /// A snapshot of what any Swift compiler in a range produces, among those used.
  ///
  /// - Parameters:
  ///   - minimum: The oldest version it holds for, or `nil` for no lower bound.
  ///   - maximum: The version it stops holding for, or `nil` for no upper bound.
  ///   - expected: The recorded snapshot, or `nil` to record one.
  ///   - fileID: The file ID of the snapshot, where it's recorded.
  ///   - filePath: The file of the snapshot, where it's recorded.
  ///   - line: The line of the snapshot, where it's recorded.
  ///   - column: The column of the snapshot, where it's recorded.
  public init(
    atLeast minimum: CompilerVersion? = nil,
    below maximum: CompilerVersion? = nil,
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) {
    entry = VersionedEntry(
      .swiftRange(minimum: minimum, maximum: maximum), expected, fileID, filePath, line, column)
  }
}

extension Compiler {
  /// A snapshot of what Swift 6.0, any 6.0.x, produces, compiled with it.
  public static func v60(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(
      entry: VersionedEntry(
        .swift(major: 6, minor: 0, patch: nil), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Swift 6.1, any 6.1.x, produces, compiled with it.
  public static func v61(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(
      entry: VersionedEntry(
        .swift(major: 6, minor: 1, patch: nil), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Swift 6.2, any 6.2.x, produces, compiled with it.
  public static func v62(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(
      entry: VersionedEntry(
        .swift(major: 6, minor: 2, patch: nil), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Swift 6.3, any 6.3.x, produces, compiled with it.
  public static func v63(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(
      entry: VersionedEntry(
        .swift(major: 6, minor: 3, patch: nil), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Swift 6.4, any 6.4.x, produces, compiled with it.
  public static func v64(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(
      entry: VersionedEntry(
        .swift(major: 6, minor: 4, patch: nil), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Swift 6.5, any 6.5.x, produces, compiled with it.
  public static func v65(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(
      entry: VersionedEntry(
        .swift(major: 6, minor: 5, patch: nil), expected, fileID, filePath, line, column))
  }
}

/// A snapshot of what the Swift compilers of an Xcode version, or a range of versions, produce.
///
/// Like ``Compiler``, but matched by the Xcode a compiler comes from:
///
/// ```swift
/// } diagnostics: {
///   Xcode.v27_2 {
///     """
///     …
///     """
///   }
///   Xcode(atLeast: "27.3") {
///     """
///     …
///     """
///   }
/// }
/// ```
///
/// A version, such as `Xcode.v27_2` or `Xcode("27.2")`, says to compile with that Xcode, as
/// ``Toolchain/xcode(_:name:)`` finds it. A range, such as `Xcode(atLeast: "27.3")`, holds the
/// output of any compiler used that comes from an Xcode in it, such as the default toolchain of
/// the selected Xcode. Xcode is only on macOS: mark tests that compare Xcode versions with
/// ``Testing/Trait/xcodeInstalled(_:)``.
///
/// ## Topics
///
/// ### Versions
///
/// - ``init(_:fileID:file:line:column:matches:)``
/// - ``init(atLeast:below:fileID:file:line:column:matches:)``
///
/// ### Releases
///
/// - ``v26_0(fileID:file:line:column:matches:)``
/// - ``v26_1(fileID:file:line:column:matches:)``
/// - ``v26_2(fileID:file:line:column:matches:)``
/// - ``v26_3(fileID:file:line:column:matches:)``
/// - ``v26_4(fileID:file:line:column:matches:)``
/// - ``v27_0(fileID:file:line:column:matches:)``
/// - ``v27_1(fileID:file:line:column:matches:)``
/// - ``v27_2(fileID:file:line:column:matches:)``
/// - ``v27_3(fileID:file:line:column:matches:)``
public struct Xcode {
  let entry: VersionedEntry

  private init(entry: VersionedEntry) {
    self.entry = entry
  }

  /// A snapshot of what an Xcode's compiler produces, compiled with it.
  ///
  /// - Parameters:
  ///   - version: The Xcode version, _e.g._ `"27.2"`, which matches 27.2 and any 27.2.x.
  ///   - expected: The recorded snapshot, or `nil` to record one.
  ///   - fileID: The file ID of the snapshot, where it's recorded.
  ///   - filePath: The file of the snapshot, where it's recorded.
  ///   - line: The line of the snapshot, where it's recorded.
  ///   - column: The column of the snapshot, where it's recorded.
  public init(
    _ version: String,
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) {
    entry = VersionedEntry(
      .xcode(xcodeComponents(version)), expected, fileID, filePath, line, column)
  }

  /// A snapshot of what the compiler of any Xcode in a range produces, among those used.
  ///
  /// - Parameters:
  ///   - minimum: The oldest Xcode version it holds for, or `nil` for no lower bound.
  ///   - maximum: The Xcode version it stops holding for, or `nil` for no upper bound.
  ///   - expected: The recorded snapshot, or `nil` to record one.
  ///   - fileID: The file ID of the snapshot, where it's recorded.
  ///   - filePath: The file of the snapshot, where it's recorded.
  ///   - line: The line of the snapshot, where it's recorded.
  ///   - column: The column of the snapshot, where it's recorded.
  public init(
    atLeast minimum: String? = nil,
    below maximum: String? = nil,
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) {
    entry = VersionedEntry(
      .xcodeRange(minimum: minimum.map(xcodeComponents), maximum: maximum.map(xcodeComponents)),
      expected, fileID, filePath, line, column)
  }
}

extension Xcode {
  /// A snapshot of what Xcode 26.0's compiler produces, compiled with it.
  public static func v26_0(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([26, 0]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 26.1's compiler produces, compiled with it.
  public static func v26_1(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([26, 1]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 26.2's compiler produces, compiled with it.
  public static func v26_2(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([26, 2]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 26.3's compiler produces, compiled with it.
  public static func v26_3(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([26, 3]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 26.4's compiler produces, compiled with it.
  public static func v26_4(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([26, 4]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 27.0's compiler produces, compiled with it.
  public static func v27_0(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([27, 0]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 27.1's compiler produces, compiled with it.
  public static func v27_1(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([27, 1]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 27.2's compiler produces, compiled with it.
  public static func v27_2(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([27, 2]), expected, fileID, filePath, line, column))
  }

  /// A snapshot of what Xcode 27.3's compiler produces, compiled with it.
  public static func v27_3(
    fileID: StaticString = #fileID,
    file filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column,
    matches expected: (() -> String)? = nil
  ) -> Self {
    Self(entry: VersionedEntry(.xcode([27, 3]), expected, fileID, filePath, line, column))
  }
}

/// Snapshots for several versions, built with ``VersionedSnapshotBuilder``.
public struct VersionedSnapshots {
  var entries: [VersionedEntry]
}

/// Builds the snapshots for several versions from ``Compiler`` and ``Xcode`` values, one per
/// line.
@resultBuilder
public enum VersionedSnapshotBuilder {
  public static func buildExpression(_ snapshot: Compiler) -> VersionedSnapshots {
    VersionedSnapshots(entries: [snapshot.entry])
  }

  public static func buildExpression(_ snapshot: Xcode) -> VersionedSnapshots {
    VersionedSnapshots(entries: [snapshot.entry])
  }

  public static func buildBlock(_ components: VersionedSnapshots...) -> VersionedSnapshots {
    VersionedSnapshots(entries: components.flatMap(\.entries))
  }

  public static func buildOptional(_ component: VersionedSnapshots?) -> VersionedSnapshots {
    component ?? VersionedSnapshots(entries: [])
  }

  public static func buildEither(first component: VersionedSnapshots) -> VersionedSnapshots {
    component
  }

  public static func buildEither(second component: VersionedSnapshots) -> VersionedSnapshots {
    component
  }

  public static func buildArray(_ components: [VersionedSnapshots]) -> VersionedSnapshots {
    VersionedSnapshots(entries: components.flatMap(\.entries))
  }

  public static func buildLimitedAvailability(
    _ component: VersionedSnapshots
  ) -> VersionedSnapshots {
    component
  }
}

struct VersionedEntry {
  enum Kind {
    case swift(major: Int, minor: Int, patch: Int?)
    case swiftRange(minimum: CompilerVersion?, maximum: CompilerVersion?)
    case xcode([Int])
    case xcodeRange(minimum: [Int]?, maximum: [Int]?)
  }

  struct Location {
    var fileID: StaticString
    var filePath: StaticString
    var line: UInt
    var column: UInt
  }

  var kind: Kind
  var expected: (() -> String)?
  var location: Location

  init(
    _ kind: Kind,
    _ expected: (() -> String)?,
    _ fileID: StaticString,
    _ filePath: StaticString,
    _ line: UInt,
    _ column: UInt
  ) {
    self.kind = kind
    self.expected = expected
    self.location = Location(fileID: fileID, filePath: filePath, line: line, column: column)
  }

  /// The toolchain the snapshot says to compile with, if it names one version.
  var toolchain: Toolchain? {
    switch kind {
    case .swift(let major, let minor, let patch):
      .swift(CompilerVersion(major, minor, patch))
    case .xcode(let components):
      .xcode(components.map(String.init).joined(separator: "."))
    case .swiftRange, .xcodeRange:
      nil
    }
  }

  /// Whether the snapshot holds a compiler's output.
  func matches(_ compiler: Toolchain.Resolved) -> Bool {
    switch kind {
    case .swift(let major, let minor, let patch):
      return compiler.version.major == major && compiler.version.minor == minor
        && (patch.map { compiler.version.patch == $0 } ?? true)
    case .swiftRange(let minimum, let maximum):
      return compiler.version.isIn(atLeast: minimum, below: maximum)
    case .xcode(let components):
      return compiler.xcodeVersion.map { $0.starts(with: components) } ?? false
    case .xcodeRange(let minimum, let maximum):
      guard let version = compiler.xcodeVersion else { return false }
      return (minimum.map { !version.lexicographicallyPrecedes($0) } ?? true)
        && (maximum.map { version.lexicographicallyPrecedes($0) } ?? true)
    }
  }

  var description: String {
    func xcode(_ components: [Int]) -> String {
      components.map(String.init).joined(separator: ".")
    }
    func bounds(_ minimum: String?, _ maximum: String?) -> String {
      [minimum.map { "≥ \($0)" }, maximum.map { "< \($0)" }].compactMap { $0 }
        .joined(separator: ", ")
    }
    switch kind {
    case .swift(let major, let minor, let patch):
      return "Swift \(major).\(minor)\(patch.map { ".\($0)" } ?? "")"
    case .swiftRange(let minimum, let maximum):
      let range = bounds(minimum.map(\.shortDescription), maximum.map(\.shortDescription))
      return range.isEmpty ? "Swift" : "Swift \(range)"
    case .xcode(let components):
      return "Xcode \(xcode(components))"
    case .xcodeRange(let minimum, let maximum):
      let range = bounds(minimum.map(xcode), maximum.map(xcode))
      return range.isEmpty ? "Xcode" : "Xcode \(range)"
    }
  }
}

private func xcodeComponents(_ version: String) -> [Int] {
  version.split(separator: ".").compactMap { Int($0) }
}

extension CompilerVersion {
  /// The version as it's usually written: `6.5` rather than `6.5.0`.
  var shortDescription: String {
    if isDevelopment { return description }
    return patch == 0 && components < 3 ? "\(major).\(minor)" : "\(major).\(minor).\(patch)"
  }
}

extension Toolchain {
  /// The toolchain a version marker in a snapshot names: `Swift 6.4`, `Swift 6.4.3`,
  /// `Xcode 27.2`, or `default`.
  init?(marker: String) {
    if marker == "default" {
      self = .default
    } else if marker.hasPrefix("Swift "),
      let version = CompilerVersion(parsing: String(marker.dropFirst("Swift ".count))),
      !version.isDevelopment
    {
      self = .swift(version)
    } else if marker.hasPrefix("Xcode "),
      case let version = String(marker.dropFirst("Xcode ".count)),
      !version.isEmpty, version.allSatisfy({ $0.isNumber || $0 == "." })
    {
      self = .xcode(version)
    } else {
      return nil
    }
    guard name == marker else { return nil }
  }
}
