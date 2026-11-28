import Foundation
import Observation

/// Keeps one window's live tokens current as its text is edited: one update
/// at a time, off the main actor, always toward the latest text. Edits made
/// while one runs are collapsed into the next. A result for text that has
/// since changed isn't shown, but the next update starts from it, so a burst
/// of typing never lexes from scratch. Typing never waits for it.
@Observable
final class LiveTokenizer {

    typealias Update = @concurrent @Sendable (LiveTokens?, SourceText) async -> LiveTokens

    /// The tokens of the latest text, once they are worked out.
    private(set) var latest: LiveTokens?
    /// Counts the results shown, so a view can tell a new one from the same.
    private(set) var generation = 0
    private let update: Update
    /// The last result worked out, shown or not: where the next update starts.
    private var base: LiveTokens?
    /// The newest text not yet lexed.
    private var pending: SourceText?
    private var isRunning = false

    init(update: @escaping Update = { @concurrent base, source in base?.updated(to: source) ?? LiveTokens(source) }) {
        self.update = update
    }

    /// The document's text changed: bring the tokens up to it once the
    /// running update, if any, is done.
    func textChanged(_ source: SourceText) {
        pending = source
        guard !isRunning else { return }
        isRunning = true
        Task { await updatePending() }
    }

    private func updatePending() async {
        while let source = pending {
            pending = nil
            let result = await update(base, source)
            base = result
            // Newer text is waiting: this result already describes old text.
            guard pending == nil else { continue }
            latest = result
            generation += 1
        }
        isRunning = false
    }
}
