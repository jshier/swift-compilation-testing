# Configuration

Learn how you can configure the environment code snippets are compiled in.

It is possible to configure the complication environment for your code snippets, and it can be done
for each 
[`assertCompilation`](<doc:assertCompilation(mode:imports:flags:message:record:of:diagnostics:fileID:file:function:line:column:)-34eas>)
or for an entire `@Test` or `@Suite`.

To configure a particular `assertCompilation`, simply pass additional arguments to the function:

```swift
await assertCompilation(mode: …, imports: …, flags: …, record: …) {
  // ...
}
```

To configure an entire `@Test` or `@Suite`, use the   [`.compilation`](<doc:Testing/Trait/compilation(mode:imports:flags:record:)>) test trait:

```swift
@Suite(
 .compilation(mode: …, imports: …, flags: …, record: …)
)
struct MySuite {
  @Test(
    .compilation(mode: …, imports: …, flags: …, record: …)
  )
  func test() async {
    // ...
  }
}
```

## Compilation mode

Source is compiled as a library by default. This gives declarations module-scope semantics and
rejects executable statements at the top level:

```swift
await assertCompilation(flags: [.languageMode(.v6)]) {
  """
  var count = 0
  """
} diagnostics: {
  """
  var count = 0
      ˄
      ╰─ error: var 'count' is not concurrency-safe because it is nonisolated global shared mutable state [#MutableGlobalVariable]
  """
}
```

Use ``CompilationMode/main`` when testing an executable-style snippet:

```swift
await assertCompilation(mode: .main) {
  """
  var count = 0
  count += 1
  """
}
```

## Imports and compiler flags

Imports are module names and are automatically written as `import` declarations:

```swift
await assertCompilation(
  imports: ["Foundation", "MyLibrary"],
  flags: [.languageMode(.v6), .warningsAsErrors]
) {
  """
  // ...
  """
}
```

Typed ``SwiftFlag`` values cover common SwiftPM settings, and string literals can be used for
flags not represented by the typed API:

```swift
await assertCompilation(flags: [.languageMode(.v6), "-warnings-as-errors"]) {
  // ...
}
```

Use ``SwiftFlag/warningsAsErrors`` and ``SwiftFlag/noWarningsAsErrors`` to control warning
handling. Since flags are passed in order, a more specific ``SwiftFlag/noWarningsAsErrors`` can
override an inherited ``SwiftFlag/warningsAsErrors`` setting.

## Swift versions

Diagnostics change between compiler releases. To test with more than one, list a snapshot per
version with ``Compiler`` and ``Xcode``, one per line, in place of a single snapshot:

```swift
await assertCompilation {
  """
  enum Direction { case north, south, east, west }
  func turn(_ direction: Direction) -> Int {
    switch direction {
    case .north: 0
    }
  }
  """
} diagnostics: {
  Compiler.v64 {
    """
    enum Direction { case north, south, east, west }
    func turn(_ direction: Direction) -> Int {
      switch direction {
      ˄
      ╰─ error: switch must be exhaustive
      ╰─ note: add missing case: '.south'
      ╰─ note: add missing case: '.east'
      ╰─ note: add missing case: '.west'
      ╰─ note: add missing cases
      case .north: 0
      }
    }
    """
  }
  Compiler.atLeast(.v65) {
    """
    enum Direction { case north, south, east, west }
    func turn(_ direction: Direction) -> Int {
      switch direction {
      ˄
      ╰─ error: switch must be exhaustive
      ╰─ note: add missing cases: '.south', '.east', '.west'
      case .north: 0
      }
    }
    """
  }
}
```

The code is compiled with the compiler the tests run with, as always, and checked against the
first snapshot that matches its version. The others are left as they are. A release, such as
`Compiler.v64`, matches any of its patches, a patch, such as `Compiler("6.4.3")`, only that
patch, and a range, such as `Compiler.atLeast(.v65)` or `Compiler.below(.v65)`, every version in
it. `Xcode.v27_2`, `Xcode("27.2")`, and `Xcode.atLeast("27")` match the Xcode the compiler comes
from instead, so follow them with a `Compiler` snapshot for compilers from elsewhere, such as on
Linux.

Versions are written as constants, such as `.v65`, or as strings, such as `"6.5"`, for patches
and releases the library doesn't name yet. Each snapshot can also be written as an initializer:

| Static                       | Initializer                  | With a string                |
| ---------------------------- | ---------------------------- | ---------------------------- |
| `Compiler.v64`               | `Compiler(.v64)`             | `Compiler("6.4")`            |
| `Compiler.atLeast(.v65)`     | `Compiler(atLeast: .v65)`    | `Compiler(atLeast: "6.5")`   |
| `Compiler.below(.v65)`       | `Compiler(below: .v65)`      | `Compiler(below: "6.5")`     |
| `Xcode.v27_2`                | `Xcode("27.2")`              |                              |
| `Xcode.atLeast("27.3")`      | `Xcode(atLeast: "27.3")`     |                              |

To record a snapshot for a version, add it without a closure, as in `Compiler("6.6")` or
`Compiler.v65()`, and run the tests with that version. If no snapshot matches the compiler, the
assertion fails.

To check every snapshot, run the tests once with each version, as a CI matrix would:

- **macOS**: select another Xcode, with
  `DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer swift test`, or by running
  `xcodebuild` from that Xcode.
- **Linux**: select a toolchain with swiftly, _e.g._ `swiftly run swift test +6.5`, or run the
  tests in the `swift` image of each version.

The package is compiled with the same compiler as the snippets, so they can import its modules
under every version.

A test that only holds for some versions can be enabled with
[`.swiftCompiler`](<doc:Testing/Trait/swiftCompiler(atLeast:below:)>):

```swift
@Test(.swiftCompiler(atLeast: .v65))
func `missing cases are listed in one note`() async {
  // ...
}
```

## Recording snapshots

Snapshots are recorded in `.missing` mode by default: a missing snapshot is written into the test
source, while existing snapshots are verified. Use ``RecordMode/all`` when intentionally updating
existing diagnostics:

```swift
await assertCompilation(record: .all) {
  """
  let value = 1 + "!"
  """
}
```

The other modes are ``RecordMode/failed``, which records failed assertions, and
``RecordMode/never``, which never writes snapshots. The latter is useful in continuous integration.
