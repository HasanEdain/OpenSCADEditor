import Foundation

/// How a finished (or stopped) child process ended.
nonisolated struct ProcessResult: Sendable, Equatable {
    /// The exit status; `nil` if the process was stopped for running too long.
    let exitCode: Int32?
    /// Standard output and standard error together, in the order written.
    let output: String
    /// Wall-clock time from launch to exit.
    let duration: Duration

    var succeeded: Bool { exitCode == 0 }
}
