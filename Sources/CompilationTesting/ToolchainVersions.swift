/// The Swift and Xcode versions with an expectation closure of their own, _e.g._ `swift6_4:` or
/// `xcode27_2:`, in the order the closures are declared.
///
/// Keep it in step with the closure parameters of `assertCompilation`.
let libraryVersions: [(label: String, toolchain: Toolchain)] =
  [
    ("swift6_0", "6.0"), ("swift6_1", "6.1"), ("swift6_2", "6.2"), ("swift6_3", "6.3"),
    ("swift6_4", "6.4"), ("swift6_5", "6.5"),
  ].map { ($0, Toolchain.swift(CompilerVersion(stringLiteral: $1))) }
  + [
    ("xcode26_0", "26.0"), ("xcode26_1", "26.1"), ("xcode26_2", "26.2"), ("xcode26_3", "26.3"),
    ("xcode26_4", "26.4"), ("xcode27_0", "27.0"), ("xcode27_1", "27.1"), ("xcode27_2", "27.2"),
    ("xcode27_3", "27.3"),
  ].map { ($0, Toolchain.xcode($1)) }

extension Toolchain {
  /// The label of the toolchain's own expectation closure, if the library has one for its
  /// version: `.swift("6.4")` is `swift6_4`, and `.xcode("27.2")` is `xcode27_2`.
  var libraryLabel: String? {
    libraryVersions.first { $0.toolchain.locator == locator }?.label
  }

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
