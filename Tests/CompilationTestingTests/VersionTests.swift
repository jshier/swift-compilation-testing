import CompilationTesting
import Testing

extension BaseSuite {
  /// Diagnostics that changed between compiler releases: from Swift 6.5, a non-exhaustive
  /// `switch` lists every missing case in one note, where 6.4 has a note per case and one more
  /// to add them all.
  ///
  /// Each assertion checks the snapshot for the compiler the tests run with, so these pass with
  /// Swift 6.4 and 6.5 alike.
  @Suite struct VersionTests {
    static let nonExhaustiveSwitch = """
      enum Direction { case north, south, east, west }
      func turn(_ direction: Direction) -> Int {
        switch direction {
        case .north: 0
        }
      }
      """

    @Test func `a snapshot per Swift version`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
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
        Compiler.v65 {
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
    }

    @Test func `a snapshot for a range of versions`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } diagnostics: {
        Compiler.below(.v65) {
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
    }

    @Test func `versions can be strings`() async {
      await assertCompilation {
        Self.nonExhaustiveSwitch
      } diagnostics: {
        Compiler(below: "6.5") {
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
        Compiler.atLeast("6.5") {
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
    }

    @Test func `the first snapshot that matches is checked`() async {
      await assertCompilation {
        """
        let x: Int = "one"
        """
      } diagnostics: {
        Compiler("5.9") {
          """
          Recorded with Swift 5.9, and only checked with it.
          """
        }
        Xcode.atLeast("26") {
          """
          let x: Int = "one"
                       ˄
                       ╰─ error: cannot convert value of type 'String' to specified type 'Int'
          """
        }
        Compiler(atLeast: "6.0") {
          """
          let x: Int = "one"
                       ˄
                       ╰─ error: cannot convert value of type 'String' to specified type 'Int'
          """
        }
      }
    }

    @Test func `outputs compare versions too`() async {
      let noteCount = CompilerOutput<String>.diagnostics.map {
        $0.components(separatedBy: "╰─ note:").count - 1
      }
      await assertCompilation(noteCount) {
        Self.nonExhaustiveSwitch
      } output: {
        Compiler(.v64) {
          """
          4
          """
        }
        Compiler(atLeast: .v65) {
          """
          1
          """
        }
      }
    }

    @Test func `no snapshot for the compiler's version fails`() async {
      await withKnownIssue {
        await assertCompilation {
          """
          let x: Int = "one"
          """
        } diagnostics: {
          Compiler("5.0") {
            """
            Never checked.
            """
          }
        }
      } matching: { issue in
        issue.description.contains("No snapshot matches Swift")
      }
    }

    @Test(.swiftCompiler(below: .v65))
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

    @Test func `releases are constants`() {
      #expect(CompilerVersion.v64 == "6.4")
      #expect(CompilerVersion.v65 == "6.5")
      #expect(CompilerVersion.v65 > .v64)
    }
  }
}
