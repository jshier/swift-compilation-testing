import Foundation

/// A Swift compiler version, _e.g._ `6.4.4` or `6.5-dev`.
///
/// Versions compare by their numeric components, so a development compiler counts as the
/// release it leads to: `"6.5-dev"` satisfies `"6.5"...`, and a missing component is zero:
/// `"6.4"` equals `"6.4.0"`.
public struct CompilerVersion: Sendable, Hashable, Comparable, CustomStringConvertible,
  ExpressibleByStringLiteral
{
  public var major: Int
  public var minor: Int
  public var patch: Int
  /// Whether the compiler is a development build (`-dev`), as in snapshot toolchains.
  public var isDevelopment: Bool

  /// How many components were given: `6.4` has 2 and `6.4.3` has 3. A snapshot for a version
  /// matches a patch only when one is given.
  let components: Int

  /// Creates a version from its components.
  ///
  /// - Parameters:
  ///   - major: The major version.
  ///   - minor: The minor version, or `nil` for 0.
  ///   - patch: The patch version, or `nil` for any patch, where that matters, as in
  ///     ``Compiler/init(_:fileID:file:line:column:matches:)``, and 0 otherwise.
  ///   - isDevelopment: Whether the compiler is a development build.
  public init(_ major: Int, _ minor: Int? = nil, _ patch: Int? = nil, isDevelopment: Bool = false) {
    self.major = major
    self.minor = minor ?? 0
    self.patch = patch ?? 0
    self.isDevelopment = isDevelopment
    self.components = patch != nil ? 3 : minor != nil ? 2 : 1
  }

  /// Parses a version such as `6.4.4` or `6.5-dev`, or the version in a compiler's
  /// `--version` banner, _e.g._ `Apple Swift version 6.4.4 (swiftlang-6.4.4.3.6 …)`.
  public init?(parsing string: String) {
    var text = Substring(string)
    if let range = text.range(of: "Swift version ") ?? text.range(of: "version ") {
      text = text[range.upperBound...]
    }
    let token = text.prefix { !$0.isWhitespace }
    let isDevelopment = token.hasSuffix("-dev")
    let numbers = token.prefix { $0.isNumber || $0 == "." }.split(separator: ".").compactMap {
      Int($0)
    }
    guard !numbers.isEmpty else { return nil }
    self.init(
      numbers[0],
      numbers.count > 1 ? numbers[1] : nil,
      numbers.count > 2 ? numbers[2] : nil,
      isDevelopment: isDevelopment
    )
  }

  public init(stringLiteral value: String) {
    guard let version = Self(parsing: value)
    else { preconditionFailure("Invalid compiler version: \(value)") }
    self = version
  }

  func isIn(atLeast minimum: Self?, below maximum: Self?) -> Bool {
    (minimum.map { self >= $0 } ?? true) && (maximum.map { self < $0 } ?? true)
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    (lhs.major, lhs.minor, lhs.patch) == (rhs.major, rhs.minor, rhs.patch)
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(major)
    hasher.combine(minor)
    hasher.combine(patch)
  }

  public var description: String {
    isDevelopment ? "\(major).\(minor)-dev" : "\(major).\(minor).\(patch)"
  }
}

extension CompilerVersion {
  /// Swift 6.0, which, as a snapshot's version, matches any 6.0.x.
  public static let v60 = Self(6, 0)

  /// Swift 6.1, which, as a snapshot's version, matches any 6.1.x.
  public static let v61 = Self(6, 1)

  /// Swift 6.2, which, as a snapshot's version, matches any 6.2.x.
  public static let v62 = Self(6, 2)

  /// Swift 6.3, which, as a snapshot's version, matches any 6.3.x.
  public static let v63 = Self(6, 3)

  /// Swift 6.4, which, as a snapshot's version, matches any 6.4.x.
  public static let v64 = Self(6, 4)

  /// Swift 6.5, which, as a snapshot's version, matches any 6.5.x.
  public static let v65 = Self(6, 5)
}

/// The compiler assertions compile with, which is the one the tests should be built with, so
/// that the package's modules can be imported: `SWIFT_EXEC`, or else the `swiftc` on the `PATH`.
///
/// Its version, and that of the Xcode it comes from, choose which of an assertion's snapshots
/// to check.
struct HostCompiler: Sendable {
  var version: CompilerVersion
  /// The version of the Xcode the compiler comes from, _e.g._ `[27, 2]`, if it comes from one.
  var xcodeVersion: [Int]?

  /// The host compiler, found once.
  static let current = Task { try await find() }

  private static func find() async throws -> Self {
    let result = try await runProcess(swiftc, ["--version"])
    guard result.isSuccess,
      let version = CompilerVersion(parsing: result.standardOutput + result.standardError)
    else {
      throw ToolError(
        description: """
          Couldn't read the version of 'swiftc': \(result.standardOutput)\(result.standardError)
          """
      )
    }
    return Self(version: version, xcodeVersion: await xcodeVersion())
  }

  var description: String {
    "Swift \(version)"
      + (xcodeVersion.map { " (Xcode \($0.map(String.init).joined(separator: ".")))" } ?? "")
  }

  /// The version of the Xcode the compiler comes from, if any.
  private static func xcodeVersion() async -> [Int]? {
    #if os(macOS)
      let environment = ProcessInfo.processInfo.environment
      var path =
        environment["SWIFT_EXEC"].flatMap { $0.isEmpty ? nil : $0 }
        ?? executableOnPath("swiftc")
      // `/usr/bin/swiftc` runs the selected Xcode's compiler, or the toolchain `TOOLCHAINS`
      // names.
      if let shim = path,
        URL(fileURLWithPath: shim).resolvingSymlinksInPath().path == "/usr/bin/swiftc"
      {
        let found = try? await runProcess(.name("xcrun"), ["--find", "swiftc"])
        path = found.flatMap {
          $0.isSuccess ? $0.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        }
      }
      guard let path = path.map({ URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }),
        let range = path.range(of: ".app/Contents/Developer/")
      else { return nil }
      let app = URL(fileURLWithPath: String(path[..<range.lowerBound]) + ".app")
      let plist = ["Contents/version.plist", "Contents/Info.plist"].lazy
        .compactMap { FileManager.default.contents(atPath: app.appendingPathComponent($0).path) }
        .compactMap {
          try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
        }
        .first
      let version = (plist?["CFBundleShortVersionString"] as? String ?? "")
        .split(separator: ".").compactMap { Int($0) }
      return version.isEmpty ? nil : version
    #else
      return nil
    #endif
  }
}

#if os(macOS)
  private func executableOnPath(_ name: String) -> String? {
    let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
    for directory in path.split(separator: ":") where !directory.isEmpty {
      let candidate = URL(fileURLWithPath: String(directory)).appendingPathComponent(name).path
      if FileManager.default.isExecutableFile(atPath: candidate) {
        return candidate
      }
    }
    return nil
  }
#endif
