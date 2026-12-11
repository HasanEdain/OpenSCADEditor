import Foundation
import os

/// Runs a child process to completion, or stops it when it runs too long.
/// In a sandboxed app the child inherits the app's sandbox, so it can read
/// only what the app can read.
nonisolated enum ProcessRunner {

    /// How long a run may take before it is stopped with SIGTERM.
    static let defaultTimeout: Duration = .seconds(120)
    /// How long a stopped process gets to exit before SIGKILL.
    static let killGrace: Duration = .seconds(2)
    /// How often a running process is checked.
    static let pollInterval: Duration = .milliseconds(50)

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "process")

    /// Launches `executable` with `arguments` and waits for it, giving it
    /// `input` on its standard input, `workingFolder` as its current folder,
    /// and `environment` over the app's own, when they're set. Throws only when the process can't be
    /// launched at all (for example `EPERM` from a quarantined executable, or
    /// a working folder the sandbox won't enter); a process that runs and
    /// fails returns its exit code and output.
    static func run(
        executable: URL,
        arguments: [String],
        input: Data? = nil,
        workingFolder: URL? = nil,
        environment: [String: String] = [:],
        timeout: Duration = defaultTimeout
    ) async throws -> ProcessResult {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        if let workingFolder { process.currentDirectoryURL = workingFolder }
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, given in given }
        }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        let inputPipe = input.map { _ in Pipe() }
        if let inputPipe { process.standardInput = inputPipe }

        let clock = ContinuousClock()
        let start = clock.now
        do {
            try process.run()
        } catch {
            logger.error("launch failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }

        // Read while it runs, so a full pipe can't stall the child; write
        // its input beside, then close it so the child sees its end.
        let handle = pipe.fileHandleForReading
        let reader = Task.detached { (try? handle.readToEnd()) ?? Data() }
        if let input, let writing = inputPipe?.fileHandleForWriting {
            Task.detached {
                do {
                    try writing.write(contentsOf: input)
                    try writing.close()
                } catch {
                    logger.error("the input couldn't be written: \(error.localizedDescription, privacy: .public)")
                }
            }
        }

        let timedOut = await waitForExit(process, start: start, clock: clock, timeout: timeout)
        let data = await reader.value
        let output = String(decoding: data, as: UTF8.self)
        let duration = clock.now - start
        if timedOut {
            logger.error("stopped after \(duration, privacy: .public): ran past its timeout")
        }
        return ProcessResult(exitCode: timedOut ? nil : process.terminationStatus,
                             output: output, duration: duration)
    }

    /// Polls until `process` exits; past `timeout`, or when the calling task
    /// is cancelled, it is sent SIGTERM, then SIGKILL after `killGrace`.
    /// Returns whether it had to be stopped.
    private static func waitForExit(
        _ process: Process, start: ContinuousClock.Instant,
        clock: ContinuousClock, timeout: Duration
    ) async -> Bool {
        var stoppedAt: ContinuousClock.Instant?
        while process.isRunning {
            let now = clock.now
            if let stoppedAt {
                if now - stoppedAt > killGrace {
                    kill(process.processIdentifier, SIGKILL)
                }
            } else if now - start > timeout || Task.isCancelled {
                process.terminate()
                stoppedAt = now
            }
            try? await Task.sleep(for: pollInterval)
        }
        return stoppedAt != nil
    }
}
