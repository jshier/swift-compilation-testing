import CompilationTesting
import Foundation
import Testing

extension BaseSuite {
  /// Diagnostics that changed between compiler releases: from Swift 6.5, a non-exhaustive
  /// `switch` lists every missing case in one note, where 6.4 has a note per case and one more
  /// to add them all.
  @Suite struct ToolchainTests {
    static let nonExhaustiveSwitch = """
      enum Direction { case north, south, east, west }
      func turn(_ direction: Direction) -> Int {
        switch direction {
        case .north: 0
        }
      }
      """

    @Test func `a closure per Swift version`() async {
      // On a machine without one of these, its closure is kept as recorded, with a warning.
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } swift6_4: {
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
      } swift6_5: {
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

    @Test func `version markers in the snapshot`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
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
    }

    @Test func `diagnostics across patch versions`() async {
      // Each patch can come from a different Xcode, which compiles with its own SDK.
      await assertCompilation(imports: ["Foundation"]) {
        Self.nonExhaustiveSwitch + "\nlet date: Date = \"today\""
      } diagnostics: {
        """
        ── Swift 6.4.0, Swift 6.4.2, Swift 6.4.3, Swift 6.4.4 ──
        import Foundation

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
        let date: Date = "today"
                         ˄
                         ╰─ error: cannot convert value of type 'String' to specified type 'Date'
        """
      }
    }

    @Test func `markers and version closures together`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } diagnostics: {
        """
        ── Swift 6.4.3 ──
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
      } swift6_5: {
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

    @Test(.xcodeInstalled())
    func `a closure per Xcode version`() async {
      await assertCompilation(imports: ["Foundation"]) {
        """
        let date: Date = "today"
        """
      } xcode27_0: {
        """
        import Foundation

        let date: Date = "today"
                         ˄
                         ╰─ error: cannot convert value of type 'String' to specified type 'Date'
        """
      } xcode27_2: {
        """
        import Foundation

        let date: Date = "today"
                         ˄
                         ╰─ error: cannot convert value of type 'String' to specified type 'Date'
        """
      } xcode27_3: {
        """
        import Foundation

        let date: Date = "today"
                         ˄
                         ╰─ error: cannot convert value of type 'String' to specified type 'Date'
        """
      }
    }

    @Test(.xcodeInstalled())
    func `Xcode versions without a closure use markers`() async {
      await assertCompilation {
        """
        let x: Int = "one"
        """
      } diagnostics: {
        """
        ── Xcode 27 ──
        let x: Int = "one"
                     ˄
                     ╰─ error: cannot convert value of type 'String' to specified type 'Int'
        """
      }
    }

    @Test func `outputs compare versions too`() async {
      let noteCount = CompilerOutput<String>.diagnostics.map {
        $0.components(separatedBy: "╰─ note:").count - 1
      }
      await assertCompilation(noteCount) {
        Self.nonExhaustiveSwitch
      } swift6_4: {
        """
        4
        """
      } swift6_5: {
        """
        1
        """
      }
    }

    @Test(.swiftCompiler(below: "6.5"))
    func `one note per missing case before 6.5`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } diagnostics: {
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
    }

    @Test(.swiftCompiler(atLeast: "6.5"))
    func `one note for all missing cases from 6.5`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } diagnostics: {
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

    @Test(
      .swiftCompiler(atLeast: "6.5", toolchain: .swift("6.5")),
      .compilation(toolchain: .swift("6.5"))
    )
    func `a suite or test can compile with another toolchain`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } diagnostics: {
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

    @Test func `toolchains with the same diagnostics share a heading`() async {
      await assertCompilation(
        toolchains: [.default.named("first"), .default.named("second")]
      ) {
        """
        let x: Int = "one"
        """
      } diagnostics: {
        """
        ── first, second ──
        let x: Int = "one"
                     ˄
                     ╰─ error: cannot convert value of type 'String' to specified type 'Int'
        """
      }
    }

    @Test func `the diagnostics output is the diagnostics assertion`() async {
      await assertCompilation(.diagnostics) {
        """
        let x: Int = "one"
        """
      } output: {
        """
        let x: Int = "one"
                     ˄
                     ╰─ error: cannot convert value of type 'String' to specified type 'Int'
        """
      }
    }

    @Test func `outputs map`() async {
      let errorCount = CompilerOutput<String>.diagnostics.map {
        $0.components(separatedBy: "╰─ error:").count - 1
      }
      await assertCompilation(errorCount) {
        """
        let x: Int = "one"
        let y: String = 2
        """
      } output: {
        """
        2
        """
      }
    }
  }

  /// Toolchains that aren't installed are skipped, not failed, and keep what was recorded.
  @Suite struct MissingToolchainTests {
    static let missing = Toolchain.swift("5.0")
    static let missingPath = Toolchain(
      name: "nowhere",
      swiftc: URL(fileURLWithPath: "/nonexistent/usr/bin/swiftc")
    )

    @Test func `a toolchain that isn't installed`() async {
      #expect(await !Self.missing.isInstalled())
      #expect(await !Self.missingPath.isInstalled())
      #expect(await Toolchain.default.isInstalled())
      await #expect(throws: (any Error).self) { try await Self.missing.version() }
    }

    @Test func `a missing toolchain keeps its recorded snapshot`() async {
      await assertCompilation(toolchains: [Self.missing]) {
        """
        let x: Int = "one"
        """
      } diagnostics: {
        """
        recorded with a toolchain this machine doesn't have
        """
      }
    }

    @Test func `a missing toolchain keeps its section of a matrix`() async {
      await assertCompilation(
        toolchains: [.default.named("installed"), Self.missing, Self.missingPath]
      ) {
        """
        let x = 1
        """
      } diagnostics: {
        """
        ── installed ──

        ── Swift 5.0, nowhere ──
        recorded with a toolchain this machine doesn't have
        """
      }
    }

    @Test(
      .enabled("Needs Swift 6.0 not to be installed") {
        await !Toolchain.swift("6.0").isInstalled()
      })
    func `a missing version keeps its closure, and new ones go around it`() async {
      await assertCompilation {
        """
        let x: Int = "one"
        """
      } diagnostics: {
        """
        ── Swift 5.0 ──
        recorded with a toolchain this machine doesn't have
        """
      } swift6_0: {
        """
        recorded with a toolchain this machine doesn't have
        """
      } swift6_4: {
        """
        let x: Int = "one"
                     ˄
                     ╰─ error: cannot convert value of type 'String' to specified type 'Int'
        """
      } swift6_5: {
        """
        let x: Int = "one"
                     ˄
                     ╰─ error: cannot convert value of type 'String' to specified type 'Int'
        """
      }
    }

    @Test func `no toolchains is skipped`() async {
      let none = await Toolchain.installed(atLeast: "99.0")
      #expect(none.isEmpty)
      await assertCompilation(toolchains: none) {
        """
        let x: Int = "one"
        """
      } diagnostics: {
        """
        never compared
        """
      }
    }

    @Test(.swiftCompiler(toolchain: Self.missing))
    func `a version condition on a missing toolchain skips the test`() {
      Issue.record("A test that needs a toolchain that isn't installed ran.")
    }
  }

  @Suite struct CompilerVersionTests {
    @Test func `compiler versions parse`() {
      #expect(
        CompilerVersion(
          parsing: """
            swift-driver version: 1.168.6 Apple Swift version 6.4.4 (swiftlang-6.4.4.3.6 clang-2100.5.3.3)
            Target: arm64-apple-macosx27.3.0
            """
        ) == "6.4.4"
      )
      #expect(
        CompilerVersion(
          parsing: "Swift version 6.4.3 (swift-6.4.3-RELEASE)\nTarget: aarch64-unknown-linux-gnu")
          == "6.4.3"
      )
      let development = CompilerVersion(
        parsing: "Apple Swift version 6.5-dev (LLVM 134f45e1f14fdd3, Swift 86f0c96bd49e0cb)"
      )
      #expect(development == "6.5")
      #expect(development?.isDevelopment == true)
      #expect(CompilerVersion(parsing: "no version here") == nil)
    }

    @Test func `compiler versions compare`() {
      #expect(CompilerVersion("6.4") < "6.4.4")
      #expect(CompilerVersion("6.4.4") < "6.5-dev")
      #expect(CompilerVersion("6.5-dev") >= "6.5")
      #expect(CompilerVersion("6.5-dev") < "6.5.1")
    }

    @Test func `the default toolchain has a version`() async throws {
      let version = try await Toolchain.default.version()
      #expect(version >= "6.0")
    }

    @Test func `toolchains are labeled by the version as written`() {
      #expect(Toolchain.swift("6.4").name == "Swift 6.4")
      #expect(Toolchain.swift("6.4.3").name == "Swift 6.4.3")
      #expect(Toolchain.swift("6.4.0").name == "Swift 6.4.0")
      #expect(Toolchain.swift("6.5", name: "next").name == "next")
      #expect(Toolchain.xcode("27.2").name == "Xcode 27.2")
    }

    @Test func `a patch version matches only that patch`() async throws {
      let release = try await Toolchain.default.version()
      let patch = Toolchain.swift(
        CompilerVersion(release.major, release.minor, release.patch)
      )
      #expect(try await patch.version() == release)
      let missingPatch = Toolchain.swift(CompilerVersion(release.major, release.minor, 99))
      #expect(await !missingPatch.isInstalled())
    }

    #if os(macOS)
      @Test func `the selected Xcode is installed`() async throws {
        let xcode = try #require(
          Toolchain.allInstalled.first { $0.name.hasPrefix("Xcode") },
          "No Xcode is installed."
        )
        #expect(await xcode.isInstalled())
        #expect(Toolchain.installed("XcodeDefault") != nil)
      }
    #else
      @Test func `Xcode isn't installed off macOS`() async {
        #expect(await !Toolchain.xcode("27").isInstalled())
      }
    #endif
  }
}
