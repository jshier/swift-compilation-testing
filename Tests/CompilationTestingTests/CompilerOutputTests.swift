import CompilationTesting
import Testing

extension BaseSuite {
  @Suite struct CompilerOutputTests {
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

    @Test func `an output can read what the compiler printed`() async {
      let neverMutated = CompilerOutput { artifact in
        artifact.compilerOutput.contains("was never mutated")
      }
      await assertCompilation(neverMutated) {
        """
        func f() -> Int {
          var x = 1
          return x
        }
        """
      } output: {
        """
        true
        """
      }
    }
  }
}
