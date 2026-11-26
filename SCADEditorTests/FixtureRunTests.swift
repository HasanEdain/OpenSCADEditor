import Foundation
import Testing
@testable import SCADEditor

@Suite("Fixture run — every fixture through the shared method")
struct FixtureRunTests {

    /// Fixtures whose asserts need a library the evaluator doesn't read yet
    /// (`evaluate-libraries`). A known issue, so each shows as unfinished,
    /// and fails loudly once it starts passing.
    static let awaitingLibraries: Set<String> = ["Language/UseInclude/Use.scad", "Language/UseInclude/Include.scad"]

    @Test(arguments: Fixture.allPaths)
    func everyFixtureRuns(_ path: String) async throws {
        guard Self.awaitingLibraries.contains(path) else {
            try await FixtureRun.run(path)
            return
        }
        try await withKnownIssue("its library is read by evaluate-libraries") {
            try await FixtureRun.run(path)
        }
    }

    @Test func findsEveryFixture() {
        #expect(Fixture.allPaths.count == 114)
        #expect(Fixture.allPaths.contains("Errors/SyntaxError.scad"))
        #expect(Fixture.allPaths.contains("Language/UseInclude/Library/Library.scad"))
    }

    // MARK: Markers

    @Test func readsMarkersAsGoldenDoes() {
        let text = """
        a = 1; // expect: WARNING (a overwritten)
        b = 2;
        c(); //expect:ERROR
        // expect: WARNING (no line) CGAL says so
        d = 1; // expect: DEPRECATED
        """
        #expect(ExpectedMessage.markers(in: text) == [
            ExpectedMessage(kind: .warning, line: 1),
            ExpectedMessage(kind: .error, line: 3),
            ExpectedMessage(kind: .warning, line: nil),
            ExpectedMessage(kind: .deprecated, line: 5),
        ])
        #expect(ExpectedMessage.markers(in: "").isEmpty)
        #expect(ExpectedMessage.markers(in: "// expect: NOTE").isEmpty)
    }

    @Test func theSyntaxErrorFixtureMarksItsOneError() async throws {
        let fixture = try await FixtureRun.run("Errors/SyntaxError.scad")
        #expect(fixture.expected.map(\.kind) == [.error])
    }

    // MARK: Expectations

    /// An expectation that records the fixtures it saw.
    private final class Recorder: FixtureExpectation {
        var seen: [String] = []
        func check(_ fixture: Fixture, sourceLocation: SourceLocation) { seen.append(fixture.path) }
    }

    @Test func runsEachExpectationOnTheFixture() async throws {
        let first = Recorder(), second = Recorder()
        try await FixtureRun.run("Examples/Cube.scad", expecting: [first, second])
        #expect(first.seen == ["Examples/Cube.scad"])
        #expect(second.seen == ["Examples/Cube.scad"])
    }

    @Test func aMissingFixtureThrows() async {
        await #expect(throws: (any Error).self) { try await FixtureRun.run("No/Such.scad") }
    }
}
