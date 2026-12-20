# Configuration

Learn how you can configure the environment code snippets are compiled in.

It is possible to configure the complication environment for your code snippets, and it can be done
for each 
[`assertCompilation`](<doc:assertCompilation(mode:imports:flags:toolchains:message:record:of:diagnostics:fileID:file:function:line:column:)-4fgvx>)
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

Diagnostics change between compiler releases. In place of a single snapshot, list one per version
with ``Compiler`` and ``Xcode``, one per line:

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
  Compiler(atLeast: "6.5") {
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

A single version, such as `Compiler.v64`, `Compiler("6.4.3")`, or
`Xcode.v27_2`, says to compile with that version as well. A range, such as
`Compiler(atLeast: "6.5")` or `Xcode(below: "27")`, holds the output of whichever
compilers in it are used, without asking for any. The default toolchain is always used, unless
`toolchains` lists the toolchains to use in its place, and each compiler's output is checked
against the first snapshot that matches it. So the test above compiles with a 6.4 and the
default toolchain: on a machine whose default is 6.5 or later, it compiles twice, and with a
6.4 default, once.

To record a version, add it without a closure, as in `Compiler("6.6")`: the library writes its
closure on the next run. A compiler that no snapshot matches fails the assertion, unless it's the
default toolchain, which only warns. Two compilers that match the same snapshot, such as 6.5 and
6.6 under `Compiler(atLeast: "6.5")`, must produce the same output.

Versions can also be compared in a single snapshot, under markers that name them. The markers
also say what to compile with, and versions with identical diagnostics share one:

```swift
await assertCompilation {
  // ...
} diagnostics: {
  """
  ── Swift 6.4.2, Swift 6.4.3 ──
  ...
  ── Xcode 27 ──
  ...
  """
}
```

A marker is `Swift` and a release or patch, `Xcode` and a version, `default`, or the name of a
toolchain passed in `toolchains`. To record markers for the first time, pass the versions in
`toolchains`:

```swift
await assertCompilation(toolchains: [.swift("6.4.3"), .swift("6.5"), .xcode("27.2")]) {
  // ...
}
```

``Toolchain/swift(_:name:)`` names a version rather than a particular install, so snapshots are
the same on every machine. `.swift("6.4")` is the newest 6.4.x installed, and `.swift("6.4.3")`
only a 6.4.3. ``Toolchain/xcode(_:name:)`` names an Xcode instead. No other toolchain manager is
needed. Compilers are found on the `PATH`, in every Xcode in `/Applications` and
`~/Applications` (whatever it's named, such as `Xcode_27.2.app`), in the Command Line Tools,
among swift.org's toolchains, and among swiftly's on Linux. Each Xcode's compiler uses its own
Xcode's SDK.

A toolchain that isn't installed doesn't fail the test. Its assertions are skipped with a warning,
and its part of the snapshot is kept as recorded, so a test that compares releases can run on a
machine, or in a CI job, that only has one of them.

Tests that compare Xcode versions can only run on macOS. Mark them with
[`.xcodeInstalled()`](<doc:Testing/Trait/xcodeInstalled(_:)>) so they're skipped elsewhere:

```swift
@Test(.xcodeInstalled())
func `diagnostics across Xcode versions`() async {
  // ...
}
```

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
