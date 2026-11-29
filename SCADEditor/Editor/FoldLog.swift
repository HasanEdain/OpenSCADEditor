import os

/// Why a fold opened by itself (a selection, an edit or find reaching into
/// it, not the user unfolding it), in the log, so an unexpected opening can
/// be traced. Positions only, never text.
nonisolated enum FoldLog {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "folding")

    static func opened(because reason: String) {
        logger.notice("fold opened: \(reason, privacy: .public)")
    }
}
