import Foundation
import Observation
import os

/// Analyses one window's document as it is edited: one analysis at a time,
/// off the main actor, always of the latest text. Edits made while one runs
/// are collapsed into the next, and a result for text that has since
/// changed is dropped, never shown. Typing never waits for it.
@Observable
final class DocumentAnalyzer {

    typealias Analyse = @concurrent @Sendable (SourceText) async -> EditorAnalysis

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "analysis")

    /// The analysis of the latest text analysed to the end.
    private(set) var latest: EditorAnalysis?
    /// Counts the analyses shown, so a view can tell a new one from the same.
    private(set) var generation = 0
    private let analyse: Analyse
    /// The newest text not yet analysed.
    private var pending: SourceText?
    private var isRunning = false

    init(analyse: @escaping Analyse) {
        self.analyse = analyse
    }

    /// An analyzer reading libraries through `libraries` and following the
    /// experimental `features`.
    convenience init(libraries: LibraryContext?, features: Set<String> = []) {
        self.init { source in await EditorAnalysis.make(source, libraries: libraries, features: features) }
    }

    /// The document's text changed: analyse it once the running analysis,
    /// if any, is done.
    func textChanged(_ source: SourceText) {
        pending = source
        guard !isRunning else { return }
        isRunning = true
        Task { await analysePending() }
    }

    private func analysePending() async {
        while let source = pending {
            pending = nil
            let result = await analyse(source)
            // Newer text is waiting: this result already describes old text.
            guard pending == nil else { continue }
            latest = result
            generation += 1
            Self.log(result)
        }
        isRunning = false
    }

    /// One JSON event per analysis shown (Swift standard → Logging).
    private static func log(_ result: EditorAnalysis) {
        let milliseconds = Int(result.duration / .milliseconds(1))
        let json = "{\"event\":\"analysis.done\",\"v\":1,\"durationMS\":\(milliseconds),"
            + "\"diagnostics\":\(result.diagnostics.count),\"files\":\(result.analysis.resolution.trees.count)}"
        logger.notice("\(json, privacy: .public)")
    }
}
