import os

/// Why the editor didn't open or apply a rename, in the log, so a silent
/// refusal can be traced.
nonisolated enum RenameLog {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "refactoring")

    static func refused(_ reason: String) {
        logger.notice("rename not made: \(reason, privacy: .public)")
    }
}
