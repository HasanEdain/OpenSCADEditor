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

    @Test func inputReachesTheChildWhole() async throws {
        // Larger than a pipe's buffer, so the write can't finish before the child reads.
        let text = String(repeating: "é cube(1);\n", count: 20_000)
        let result = try await ProcessRunner.run(executable: shell, arguments: ["-c", "cat"], input: Data(text.utf8))
        #expect(result.succeeded)
        #expect(result.output == text)
    }

    @Test func emptyInputEndsAtOnce() async throws {
        let result = try await ProcessRunner.run(executable: shell, arguments: ["-c", "cat; echo done"], input: Data())
        #expect(result.output == "done\n")
    }

    @Test func theChildStartsInTheWorkingFolder() async throws {
        let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        let result = try await ProcessRunner.run(executable: shell, arguments: ["-c", "pwd -P"], workingFolder: folder)
        let printed = URL(filePath: result.output.trimmingCharacters(in: .newlines), directoryHint: .isDirectory)
        #expect(printed.standardizedFileURL == folder.standardizedFileURL)
    }

    @Test func aWorkingFolderThatDoesntExistIsALaunchFailure() async {
        await #expect(throws: (any Error).self) {
            try await ProcessRunner.run(executable: shell, arguments: ["-c", "true"],
                                        workingFolder: URL(filePath: "/nonexistent/folder"))
        }
    }
}
