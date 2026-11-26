import Foundation
import Testing
@testable import SCADEditor

@Suite("ProcessRunner — running a child process")
struct ProcessRunnerTests {

    private let shell = URL(filePath: "/bin/sh")

    @Test func returnsExitCodeAndBothStreams() async throws {
        let result = try await ProcessRunner.run(executable: shell,
                                                 arguments: ["-c", "echo out; echo err >&2; exit 3"])
        #expect(result.exitCode == 3)
        #expect(!result.succeeded)
        #expect(result.output.contains("out"))
        #expect(result.output.contains("err"))
    }

    @Test func aCleanExitSucceeds() async throws {
        let result = try await ProcessRunner.run(executable: shell, arguments: ["-c", "true"])
        #expect(result.exitCode == 0)
        #expect(result.succeeded)
    }

    @Test func aLongRunIsStopped() async throws {
        let result = try await ProcessRunner.run(executable: shell, arguments: ["-c", "sleep 30"],
                                                 timeout: .milliseconds(200))
        #expect(result.exitCode == nil)
        #expect(result.duration < .seconds(10))
    }

    @Test func aMissingExecutableThrows() async {
        await #expect(throws: (any Error).self) {
            try await ProcessRunner.run(executable: URL(filePath: "/nonexistent/tool"), arguments: [])
        }
    }

    @Test func largeOutputDoesNotStall() async throws {
        // More than a pipe's buffer, so the reader must drain while it runs.
        let result = try await ProcessRunner.run(executable: shell,
                                                 arguments: ["-c", "yes x | head -c 1000000"])
        #expect(result.exitCode == 0)
        #expect(result.output.utf8.count == 1_000_000)
    }
}
