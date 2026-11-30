import Foundation
import os

/// Finds out whether an OpenSCAD can render: it holds the tool, macOS
/// lets it launch, and `--version` reports the one version this release
/// supports (`ENGINEERING_LOCAL.md`).
nonisolated enum OpenSCADCheck {

    /// Runs a command, as `ProcessRunner` does; tests pass their own.
    typealias Runner = @Sendable (URL, [String]) async throws -> ProcessResult

    /// How long `--version` may take: it answers at once.
    static let versionTimeout: Duration = .seconds(15)

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "openscad")

    static func status(of install: OpenSCADInstall) async -> OpenSCADStatus {
        await status(executable: install.executableURL, exists: install.hasExecutable,
                     isQuarantined: install.isQuarantined) { url, arguments in
            try await ProcessRunner.run(executable: url, arguments: arguments, timeout: versionTimeout)
        }
    }

    /// The status from the install's facts and `run`'s answer to `--version`.
    static func status(executable: URL, exists: Bool, isQuarantined: Bool, run: Runner) async -> OpenSCADStatus {
        guard exists else {
            logger.notice("the chosen app has no OpenSCAD executable")
            return .notOpenSCAD
        }
        guard !isQuarantined else {
            logger.notice("the chosen OpenSCAD is quarantined")
            return .quarantined
        }
        let result: ProcessResult
        do {
            result = try await run(executable, OpenSCADArguments.version())
        } catch {
            logger.error("OpenSCAD didn't launch: \(error.localizedDescription, privacy: .public)")
            return .wontRun
        }
        guard result.succeeded else {
            logger.error("OpenSCAD --version failed with exit code \(result.exitCode.map(String.init) ?? "none", privacy: .public)")
            return .wontRun
        }
        let found = OpenSCADVersion.parse(result.output)
        guard found == OpenSCADVersion.required, let found else {
            logger.notice("OpenSCAD reports \(found ?? "no version", privacy: .public), not \(OpenSCADVersion.required, privacy: .public)")
            return .wrongVersion(found: found)
        }
        return .ready(version: found)
    }
}
