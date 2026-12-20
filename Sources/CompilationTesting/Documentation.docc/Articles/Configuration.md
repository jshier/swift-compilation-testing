# Configuration

Learn how you can configure the environment code snippets are compiled in.

It is possible to configure the complication environment for your code snippets, and it can be done
for each 
[`assertCompilation`](<doc:assertCompilation(mode:imports:flags:toolchains:message:record:of:diagnostics:fileID:file:function:line:column:)>)
or for an entire `@Test` or `@Suite`.

To configure a particular `assertCompilation`, simply pass additional arguments to the function:

```swift
await assertCompilation(mode: …, imports: …, flags: …, toolchains: …, record: …) {
  // ...
}
```

To configure an entire `@Test` or `@Suite`, use the   [`.compilation`](<doc:Testing/Trait/compilation(mode:imports:flags:toolchain:record:)>) test trait:

```swift
@Suite(
 .compilation(mode: …, imports: …, flags: …, toolchain: …, record: …)
)
struct MySuite {
  @Test(
    .compilation(mode: …, imports: …, flags: …, toolchain: …, record: …)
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

Diagnostics change between compiler releases. Pass `toolchains` to compile a snippet with several
compilers at once. Each one's diagnostics are rendered under a heading with its name, and
compilers with identical diagnostics share a heading, so only the differences stand out:

```swift
await assertCompilation(toolchains: [.swift("6.4"), .swift("6.5")]) {
  """
  enum Direction { case north, south, east, west }
  func turn(_ direction: Direction) -> Int {
    switch direction {
    case .north: 0
    }
  }
  """
} diagnostics: {
  """
  ── Swift 6.4 ──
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
  ── Swift 6.5 ──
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
```

``Toolchain/swift(_:name:)`` names a version rather than a particular install, so the snapshot's
headings are the same on every machine. `.swift("6.4")` is the newest 6.4.x installed, and
`.swift("6.4.3")` only a 6.4.3. ``Toolchain/xcode(_:name:)`` names an Xcode instead:

```swift
await assertCompilation(toolchains: [.xcode("27.2"), .xcode("27.3")]) {
  // ...
}
```

No other toolchain manager is needed. Compilers are found on the `PATH`, in every Xcode in
`/Applications` and `~/Applications` (whatever it's named, such as `Xcode_27.2.app`), in the
Command Line Tools, among swift.org's toolchains, and among swiftly's on Linux. Each Xcode's
compiler uses its own Xcode's SDK. ``Toolchain/installed(_:name:)`` and
``Toolchain/init(name:swiftc:)`` pick a particular toolchain instead.

A toolchain that isn't installed doesn't fail the test. Its assertions are skipped with a warning,
and its part of the snapshot is kept as recorded, so a test that compares releases can run on a
machine, or in a CI job, that only has one of them.

To compile every assertion in a test or suite with another toolchain, pass it to the
[`.compilation`](<doc:Testing/Trait/compilation(mode:imports:flags:toolchain:record:)>) trait. To
run a test only with some compilers, use
[`.swiftCompiler`](<doc:Testing/Trait/swiftCompiler(atLeast:below:toolchain:)>):

```swift
@Test(.swiftCompiler(atLeast: "6.5"))
func `missing cases are listed in one note`() async {
  // ...
}
```

> Important: SwiftPM builds the package's modules with the compiler that builds the tests, and
> other compilers can't import them. Code compiled with another toolchain can import modules
> from the SDK and the standard library, but not the package's own.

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
