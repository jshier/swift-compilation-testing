import Foundation
import Subprocess

#if canImport(System)
  import System
#else
  import SystemPackage
#endif

/// A Swift toolchain whose compiler compiles assertion snippets.
///
/// By default, assertions use the `swiftc` found by the test process (or the one named by the
/// `SWIFT_EXEC` environment variable). A different toolchain can be used for a test or suite
/// with the ``Testing/Trait/compilation(mode:imports:flags:toolchain:record:)`` trait, or several
/// compared side by side in a single snapshot:
///
/// ```swift
/// await assertCompilation(toolchains: [.swift("6.4"), .swift("6.5")]) {
///   """
///   enum Direction { case north, south, east, west }
///   func turn(_ d: Direction) -> Int { switch d { case .north: 1 } }
///   """
/// } diagnostics: {
///   """
///   ── Swift 6.4 ──
///   …
///   ── Swift 6.5 ──
///   …
///   """
/// }
/// ```
///
/// Toolchains named by Swift version, with ``swift(_:name:)``, or by Xcode version, with
/// ``xcode(_:name:)``, are looked for when they're first used: on the `PATH`, in every installed
/// Xcode, and in the standard locations for other toolchains. When none is installed, assertions
/// that use it are skipped with a warning and keep their recorded output, so a test that
/// compares Swift versions can run on machines that have only some of them.
public struct Toolchain: Sendable, Hashable, CustomStringConvertible {
  /// A short name for the toolchain, used to label its output in snapshots.
  public var name: String

  let locator: Locator

  enum Locator: Sendable, Hashable {
    /// `SWIFT_EXEC`, else `swiftc` on the `PATH`.
    case environment
    /// A `swiftc` at a path.
    case path(String)
    /// The newest installed compiler of a release, or of an exact patch.
    case swift(major: Int, minor: Int, patch: Int?)
    /// The newest installed Xcode whose version starts with these components.
    case xcode([Int])
  }

  /// Creates a toolchain from the path to its `swiftc`.
  ///
  /// If there's no executable at the path when the toolchain is used, assertions that use it are
  /// skipped with a warning, as for a toolchain that isn't installed.
  ///
  /// - Parameters:
  ///   - name: A short name used to label the toolchain's output in snapshots.
  ///   - swiftc: The path to the toolchain's `swiftc` executable.
  public init(name: String, swiftc: URL) {
    self.init(name: name, locator: .path(swiftc.path))
  }

  init(name: String, locator: Locator) {
    self.name = name
    self.locator = locator
  }

  /// The toolchain the test process runs with: `SWIFT_EXEC` if set, otherwise `swiftc` on the
  /// `PATH`.
  public static var `default`: Self {
    Self(name: "default", locator: .environment)
  }

  /// The newest installed compiler of a Swift release or patch, _e.g._ `.swift("6.5")` or
  /// `.swift("6.4.3")`.
  ///
  /// Without a patch version, `.swift("6.4")` is the newest 6.4.x installed. With one,
  /// `.swift("6.4.3")` is only a 6.4.3 compiler. Releases are preferred to development
  /// snapshots, which count as the release they lead to (`6.5-dev` is a 6.5.0).
  ///
  /// Candidates are the default toolchain, every installed Xcode's, and every toolchain in
  /// ``allInstalled``, so different patches of a release can come from different Xcodes: each
  /// compiles with its own Xcode's macOS SDK. The toolchain is looked for when it's first used,
  /// not when it's created, so a test can name a version that isn't installed everywhere it
  /// runs: there, assertions that use it are skipped with a warning.
  ///
  /// - Parameters:
  ///   - version: The release, _e.g._ `"6.4"`, or the patch, _e.g._ `"6.4.3"`.
  ///   - name: A label for the toolchain's output in snapshots. Defaults to the version as
  ///     written, _e.g._ `Swift 6.4`, which doesn't depend on where the compiler is installed.
  public static func swift(_ version: CompilerVersion, name: String? = nil) -> Self {
    let patch = version.components >= 3 ? version.patch : nil
    return Self(
      name: name ?? "Swift \(version.major).\(version.minor)\(patch.map { ".\($0)" } ?? "")",
      locator: .swift(major: version.major, minor: version.minor, patch: patch)
    )
  }

  /// The toolchain of an installed Xcode, _e.g._ `.xcode("27.2")`.
  ///
  /// The version matches the Xcodes whose versions start with it, and the newest is used:
  /// `.xcode("27")` is the newest Xcode 27, and `.xcode("27.2")` the newest 27.2.x. Xcodes are
  /// found wherever they're installed in `/Applications` or `~/Applications`, under any name,
  /// such as `Xcode_27.2.app` or `Xcode-beta.app`. The compiler uses its own Xcode's macOS SDK.
  ///
  /// Xcode is only on macOS. Elsewhere, as where no matching Xcode is installed, assertions
  /// that use the toolchain are skipped with a warning.
  ///
  /// - Parameters:
  ///   - version: The Xcode version, _e.g._ `"27.2"`.
  ///   - name: A label for the toolchain's output in snapshots. Defaults to `Xcode 27.2`.
  public static func xcode(_ version: String, name: String? = nil) -> Self {
    Self(
      name: name ?? "Xcode \(version)",
      locator: .xcode(version.split(separator: ".").compactMap { Int($0) })
    )
  }

  /// Returns a copy of this toolchain with a different label.
  public func named(_ name: String) -> Self {
    var copy = self
    copy.name = name
    return copy
  }

  public var description: String { name }

  /// Every toolchain installed in the standard locations.
  ///
  /// - On macOS: every Xcode's toolchain, named after the Xcode (_e.g._ `Xcode_27.2`; the
  ///   selected Xcode first, then the newest), the Command Line Tools', then the `.xctoolchain`
  ///   bundles in `~/Library/Developer/Toolchains` and `/Library/Developer/Toolchains` (where
  ///   swift.org's installers and swiftly put them), named after their directories.
  /// - On Linux: the toolchains swiftly installs, in `$SWIFTLY_TOOLCHAINS_DIR`, or the
  ///   `toolchains` directory of `$SWIFTLY_HOME_DIR`, `$XDG_DATA_HOME/swiftly`, or
  ///   `~/.local/share/swiftly`.
  /// - On Windows: the toolchains in `%LOCALAPPDATA%\Programs\Swift\Toolchains`.
  ///
  /// A toolchain installed elsewhere, such as the one in a Docker image, can still be used as
  /// the ``default`` toolchain or with ``init(name:swiftc:)``.
  public static var allInstalled: [Self] {
    installedToolchains().map { Self(name: $0.name, locator: .path($0.swiftc)) }
  }

  /// An installed toolchain, found by name, bundle identifier, or alias.
  ///
  /// - Parameters:
  ///   - identifier: A toolchain's directory name, with or without the `.xctoolchain`
  ///     extension, its bundle identifier (_e.g._ `org.swift.65202612091a`), or one of its
  ///     aliases; or an Xcode's name (_e.g._ `Xcode_27.2`) or `Xcode 27.2`.
  ///   - name: A label for the toolchain's output in snapshots. Defaults to `identifier`.
  /// - Returns: The toolchain, or `nil` if none is installed with that identifier.
  public static func installed(_ identifier: String, name: String? = nil) -> Self? {
    installedToolchains()
      .first { $0.identifiers.contains(identifier) }
      .map { Self(name: name ?? identifier, locator: .path($0.swiftc)) }
  }

  /// Installed toolchains whose compiler versions fall in a range, newest first.
  ///
  /// Toolchains are named after their directories, which differ between machines and
  /// installers. To compare versions in a snapshot that every machine agrees on, use
  /// ``swift(_:name:)`` or ``xcode(_:name:)``.
  ///
  /// - Parameters:
  ///   - minimum: The oldest version to include, or `nil` for no lower bound.
  ///   - maximum: The version to stop below, or `nil` for no upper bound.
  public static func installed(
    atLeast minimum: CompilerVersion? = nil,
    below maximum: CompilerVersion? = nil
  ) async -> [Self] {
    var matches: [(Self, CompilerVersion)] = []
    for toolchain in allInstalled {
      guard let version = try? await toolchain.version(),
        version.isIn(atLeast: minimum, below: maximum)
      else { continue }
      matches.append((toolchain, version))
    }
    return matches.sorted { $0.1 > $1.1 }.map(\.0)
  }

  /// The version of the toolchain's compiler.
  ///
  /// - Throws: An error if the toolchain isn't installed, or its compiler can't be run.
  public func version() async throws -> CompilerVersion {
    try await resolve().version
  }

  /// Whether the toolchain is installed on this machine.
  ///
  /// A toolchain whose `swiftc` is present but can't be run counts as installed, so assertions
  /// that use it fail rather than skip. So does the ``default`` toolchain, whose `swiftc` is
  /// whatever the `PATH` or `SWIFT_EXEC` name.
  public func isInstalled() async -> Bool {
    do {
      _ = try await resolve()
      return true
    } catch is ToolchainNotInstalled {
      return false
    } catch {
      return true
    }
  }

  struct Resolved: Sendable {
    var executable: Subprocess.Executable
    var version: CompilerVersion
    /// The macOS SDK of the Xcode or Command Line Tools the compiler belongs to, if it belongs
    /// to one.
    var sdk: String?
    /// The compiler's own path, with links resolved, and `/usr/bin/swiftc` resolved to the
    /// compiler it runs, or `nil` if it can't be found.
    var path: String?
    /// The version of the Xcode the compiler belongs to, if it belongs to one.
    var xcodeVersion: [Int]?
  }

  func resolve() async throws -> Resolved {
    switch locator {
    case .environment:
      let swiftc = ProcessInfo.processInfo.environment["SWIFT_EXEC"].flatMap {
        $0.isEmpty ? nil : $0
      }
      return try await Self.resolve(swiftc: swiftc)

    case .path(let path):
      guard FileManager.default.isExecutableFile(atPath: path)
      else {
        throw ToolchainNotInstalled(toolchain: self, reason: "there's no 'swiftc' at \(path).")
      }
      return try await Self.resolve(swiftc: path)

    case .swift(let major, let minor, let patch):
      let version = "\(major).\(minor)\(patch.map { ".\($0)" } ?? "")"
      let path = try await Self.lookupCache.value(for: "swift \(version)") {
        await Self.findCompiler { compiler in
          compiler.major == major && compiler.minor == minor
            && (patch.map { compiler.patch == $0 } ?? true)
        }
      }
      guard let path
      else {
        throw ToolchainNotInstalled(
          toolchain: self,
          reason: "no Swift \(version) compiler was found \(Self.searchedLocations)."
        )
      }
      return try await Self.resolve(swiftc: path)

    case .xcode(let components):
      let version = components.map(String.init).joined(separator: ".")
      #if os(macOS)
        let xcode = installedXcodes()
          .filter { $0.version.starts(with: components) && !components.isEmpty }
          .max { $0.version.lexicographicallyPrecedes($1.version) }
        guard let xcode
        else {
          throw ToolchainNotInstalled(
            toolchain: self,
            reason: """
              no Xcode \(version) was found in /Applications or ~/Applications. Installed: \
              \(installedXcodes().map(\.versionString).joined(separator: ", ")).
              """
          )
        }
        return try await Self.resolve(swiftc: xcode.swiftc)
      #else
        throw ToolchainNotInstalled(toolchain: self, reason: "Xcode \(version) is only on macOS.")
      #endif
    }
  }

  private static let lookupCache = AsyncCache<String, String?>()
  private static let resolvedCache = AsyncCache<String, Resolved>()

  private static func resolve(swiftc: String?) async throws -> Resolved {
    try await resolvedCache.value(for: swiftc ?? "") {
      let executable: Subprocess.Executable =
        swiftc.map { .path(FilePath($0)) } ?? .name(swiftcExecutableName)
      let banner: String
      do {
        banner = try await runChecked(executable, ["--version"])
      } catch {
        throw ToolError(
          description: "Couldn't run '\(swiftc ?? swiftcExecutableName)': \(error)"
        )
      }
      guard let version = CompilerVersion(parsing: banner)
      else {
        throw ToolError(description: "Unrecognized compiler version: \(banner)")
      }
      var path = swiftc ?? executableOnPath(swiftcExecutableName)
      #if os(macOS)
        // `/usr/bin/swiftc` runs the selected Xcode's compiler, or the one `TOOLCHAINS` names.
        if path.map({ URL(fileURLWithPath: $0).resolvingSymlinksInPath().path })
          == "/usr/bin/swiftc"
        {
          path = try? await runChecked(.name("xcrun"), ["--find", "swiftc"])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        }
      #endif
      path = path.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
      return Resolved(
        executable: executable,
        version: version,
        sdk: swiftc.flatMap(sdk(of:)),
        path: path,
        xcodeVersion: path.flatMap(xcodeVersion(ofCompilerAt:))
      )
    }
  }

  /// The best compiler among the candidates whose version matches: releases before
  /// development snapshots, then the highest patch, then the first found.
  private static func findCompiler(
    matching matches: @escaping @Sendable (CompilerVersion) -> Bool
  ) async -> String? {
    var candidates: [String] = []
    if let swiftExec = ProcessInfo.processInfo.environment["SWIFT_EXEC"], !swiftExec.isEmpty {
      candidates.append(swiftExec)
    }
    if let onPath = executableOnPath(swiftcExecutableName) {
      candidates.append(onPath)
    }
    candidates += installedToolchains().map(\.swiftc)
    var seen: Set<String> = []
    candidates = candidates.filter {
      seen.insert(URL(fileURLWithPath: $0).resolvingSymlinksInPath().path).inserted
    }

    let versions = await withTaskGroup(of: (Int, CompilerVersion?).self) { group in
      for (index, candidate) in candidates.enumerated() {
        group.addTask { (index, try? await resolve(swiftc: candidate).version) }
      }
      var versions = [CompilerVersion?](repeating: nil, count: candidates.count)
      for await (index, version) in group { versions[index] = version }
      return versions
    }
    let found = zip(candidates, versions).enumerated().compactMap {
      offset, element -> (index: Int, path: String, version: CompilerVersion)? in
      guard let version = element.1, matches(version) else { return nil }
      return (offset, element.0, version)
    }
    return found.min { a, b in
      if a.version.isDevelopment != b.version.isDevelopment { return !a.version.isDevelopment }
      if a.version != b.version { return a.version > b.version }
      return a.index < b.index
    }?.path
  }

  private static var searchedLocations: String {
    #if os(macOS)
      """
      on the PATH, in any Xcode, or in ~/Library/Developer/Toolchains or \
      /Library/Developer/Toolchains
      """
    #elseif os(Windows)
      "on the Path or in %LOCALAPPDATA%\\Programs\\Swift\\Toolchains"
    #else
      "on the PATH or among swiftly's toolchains"
    #endif
  }
}

/// The error thrown for a toolchain that isn't installed. Assertions skip it rather than fail.
struct ToolchainNotInstalled: Error, CustomStringConvertible {
  var toolchain: Toolchain
  var reason: String

  var description: String {
    "The '\(toolchain.name)' toolchain isn't installed: \(reason)"
  }
}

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

  /// How many components were given: `6.4` has 2 and `6.4.3` has 3. ``Toolchain/swift(_:name:)``
  /// matches a patch only when one is given.
  let components: Int

  /// Creates a version from its components.
  ///
  /// - Parameters:
  ///   - major: The major version.
  ///   - minor: The minor version, or `nil` for 0.
  ///   - patch: The patch version, or `nil` for any patch, where that matters, as in
  ///     ``Toolchain/swift(_:name:)``, and 0 otherwise.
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

// MARK: - Finding toolchains

#if os(Windows)
  private let swiftcExecutableName = "swiftc.exe"
  private let pathSeparator: Character = ";"
#else
  private let swiftcExecutableName = "swiftc"
  private let pathSeparator: Character = ":"
#endif

private func executableOnPath(_ name: String) -> String? {
  let environment = ProcessInfo.processInfo.environment
  let path = environment["PATH"] ?? environment["Path"] ?? ""
  for directory in path.split(separator: pathSeparator) where !directory.isEmpty {
    let candidate = URL(fileURLWithPath: String(directory)).appendingPathComponent(name).path
    if FileManager.default.isExecutableFile(atPath: candidate) {
      return candidate
    }
  }
  return nil
}

/// The macOS SDK that belongs with a compiler from an Xcode or the Command Line Tools.
///
/// An Xcode's compiler is paired with that Xcode's SDK, as Xcode does: an older compiler can't
/// always read a newer SDK's interfaces. Other toolchains, such as swift.org's, use the selected
/// Xcode's.
private func sdk(of swiftc: String) -> String? {
  #if os(macOS)
    let path = URL(fileURLWithPath: swiftc).resolvingSymlinksInPath().path
    let sdk: String
    if let range = path.range(of: "/Contents/Developer/Toolchains/") {
      sdk =
        path[..<range.lowerBound]
        + "/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
    } else if path.hasPrefix(commandLineToolsDirectory + "/") {
      sdk = commandLineToolsDirectory + "/SDKs/MacOSX.sdk"
    } else {
      return nil
    }
    return FileManager.default.fileExists(atPath: sdk) ? sdk : nil
  #else
    return nil
  #endif
}

private let commandLineToolsDirectory = "/Library/Developer/CommandLineTools"

/// The version of the Xcode a compiler belongs to, _e.g._ `[27, 2]`, if it belongs to one.
private func xcodeVersion(ofCompilerAt path: String) -> [Int]? {
  #if os(macOS)
    guard let range = path.range(of: "/Contents/Developer/") else { return nil }
    let version = xcodeVersionString(app: URL(fileURLWithPath: String(path[..<range.lowerBound])))
    let components = version.split(separator: ".").compactMap { Int($0) }
    return components.isEmpty ? nil : components
  #else
    return nil
  #endif
}

#if os(macOS)
  /// An Xcode app's version, _e.g._ `27.2`, from its `version.plist` or `Info.plist`.
  private func xcodeVersionString(app: URL) -> String {
    let plist = ["Contents/version.plist", "Contents/Info.plist"].lazy
      .compactMap { FileManager.default.contents(atPath: app.appendingPathComponent($0).path) }
      .compactMap {
        try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
      }
      .first
    return plist?["CFBundleShortVersionString"] as? String ?? ""
  }
#endif

private struct InstalledToolchain {
  var name: String
  var swiftc: String
  var identifiers: Set<String>
}

#if os(macOS)
  struct InstalledXcode {
    /// The app's name, _e.g._ `Xcode_27.2`.
    var name: String
    /// The app's version, _e.g._ `[27, 2]`.
    var version: [Int]
    var versionString: String
    var swiftc: String
    var isSelected: Bool
  }

  /// The selected developer directory: `DEVELOPER_DIR`, else `xcode-select`'s.
  private func selectedDeveloperDirectory() -> String? {
    if let developerDirectory = ProcessInfo.processInfo.environment["DEVELOPER_DIR"],
      !developerDirectory.isEmpty
    {
      return URL(fileURLWithPath: developerDirectory).resolvingSymlinksInPath().path
    }
    return URL(fileURLWithPath: "/var/db/xcode_select_link").resolvingSymlinksInPath().path
  }

  /// Every Xcode in `/Applications` and `~/Applications` (and one folder deep in them, as in
  /// `/Applications/Xcodes`), plus the selected one wherever it is: the selected first, then
  /// the newest.
  func installedXcodes() -> [InstalledXcode] {
    let fileManager = FileManager.default
    let selected = selectedDeveloperDirectory()
    var apps: [URL] = []
    if let selected, selected.hasSuffix("/Contents/Developer") {
      apps.append(URL(fileURLWithPath: String(selected.dropLast("/Contents/Developer".count))))
    }
    let roots = [
      URL(fileURLWithPath: "/Applications"),
      URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Applications"),
    ]
    for root in roots {
      for item in ((try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []).sorted() {
        let url = root.appendingPathComponent(item)
        if item.hasSuffix(".app") {
          apps.append(url)
        } else if item.localizedCaseInsensitiveContains("xcode") {
          for nested in ((try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []).sorted()
          where nested.hasSuffix(".app") {
            apps.append(url.appendingPathComponent(nested))
          }
        }
      }
    }

    var xcodes: [InstalledXcode] = []
    var seen: Set<String> = []
    for app in apps {
      let app = app.resolvingSymlinksInPath()
      let developer = app.appendingPathComponent("Contents/Developer").path
      let swiftc = developer + "/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
      guard fileManager.isExecutableFile(atPath: swiftc), seen.insert(app.path).inserted
      else { continue }
      let versionString = xcodeVersionString(app: app)
      xcodes.append(
        InstalledXcode(
          name: app.deletingPathExtension().lastPathComponent,
          version: versionString.split(separator: ".").compactMap { Int($0) },
          versionString: versionString,
          swiftc: swiftc,
          isSelected: developer == selected
        )
      )
    }
    return xcodes.sorted {
      if $0.isSelected != $1.isSelected { return $0.isSelected }
      return $1.version.lexicographicallyPrecedes($0.version)
    }
  }
#endif

private func installedToolchains() -> [InstalledToolchain] {
  let fileManager = FileManager.default
  let environment = ProcessInfo.processInfo.environment
  let home = URL(fileURLWithPath: NSHomeDirectory())
  var toolchains: [InstalledToolchain] = []
  var seen: Set<String> = []

  func add(name: String, swiftc: String, identifiers: Set<String>) {
    guard fileManager.isExecutableFile(atPath: swiftc)
    else { return }
    // A link such as `swift-latest` names the toolchain it points to.
    let resolved = URL(fileURLWithPath: swiftc).resolvingSymlinksInPath().path
    if let index = toolchains.firstIndex(where: {
      URL(fileURLWithPath: $0.swiftc).resolvingSymlinksInPath().path == resolved
    }) {
      toolchains[index].identifiers.formUnion(identifiers)
      return
    }
    guard seen.insert(resolved).inserted else { return }
    toolchains.append(InstalledToolchain(name: name, swiftc: swiftc, identifiers: identifiers))
  }

  #if os(macOS)
    for xcode in installedXcodes() {
      var identifiers: Set<String> = [xcode.name, "Xcode \(xcode.versionString)"]
      if xcode.isSelected {
        identifiers.formUnion(["XcodeDefault", "com.apple.dt.toolchain.XcodeDefault"])
      }
      add(name: xcode.name, swiftc: xcode.swiftc, identifiers: identifiers)
    }
    add(
      name: "CommandLineTools",
      swiftc: commandLineToolsDirectory + "/usr/bin/swiftc",
      identifiers: ["CommandLineTools"]
    )

    var roots = [
      home.appendingPathComponent("Library/Developer/Toolchains"),
      URL(fileURLWithPath: "/Library/Developer/Toolchains"),
    ]
    if let swiftly = environment["SWIFTLY_TOOLCHAINS_DIR"], !swiftly.isEmpty {
      roots.insert(URL(fileURLWithPath: swiftly), at: 0)
    }
    for root in roots {
      let items = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
      for item in items.sorted() where item.hasSuffix(".xctoolchain") {
        let bundle = root.appendingPathComponent(item).resolvingSymlinksInPath()
        let name = String(item.dropLast(".xctoolchain".count))
        var identifiers: Set<String> = [item, name]
        if let data = fileManager.contents(
          atPath: bundle.appendingPathComponent("Info.plist").path),
          let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
            as? [String: Any]
        {
          if let id = plist["CFBundleIdentifier"] as? String { identifiers.insert(id) }
          if let aliases = plist["Aliases"] as? [String] { identifiers.formUnion(aliases) }
        }
        add(
          name: name,
          swiftc: bundle.appendingPathComponent("usr/bin/swiftc").path,
          identifiers: identifiers
        )
      }
    }
  #elseif os(Windows)
    if let localAppData = environment["LOCALAPPDATA"] {
      let root = URL(fileURLWithPath: localAppData)
        .appendingPathComponent("Programs/Swift/Toolchains")
      let items = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
      for item in items.sorted() {
        add(
          name: item,
          swiftc: root.appendingPathComponent(item)
            .appendingPathComponent("usr/bin/swiftc.exe").path,
          identifiers: [item]
        )
      }
    }
  #else
    // swiftly, which names each toolchain's directory after its version or snapshot.
    let swiftlyHome =
      environment["SWIFTLY_HOME_DIR"].map { URL(fileURLWithPath: $0) }
      ?? environment["XDG_DATA_HOME"].map {
        URL(fileURLWithPath: $0).appendingPathComponent("swiftly")
      }
      ?? home.appendingPathComponent(".local/share/swiftly")
    let root =
      environment["SWIFTLY_TOOLCHAINS_DIR"].map { URL(fileURLWithPath: $0) }
      ?? swiftlyHome.appendingPathComponent("toolchains")
    let items = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
    for item in items.sorted() {
      add(
        name: item,
        swiftc: root.appendingPathComponent(item).appendingPathComponent("usr/bin/swiftc").path,
        identifiers: [item]
      )
    }
  #endif
  return toolchains
}
