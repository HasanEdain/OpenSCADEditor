import Foundation
import Observation

/// Keeps one window's live tokens current as its text is edited: one update
/// at a time, off the main actor, always toward the latest text. Edits made
/// while one runs are collapsed into the next. A result for text that has
/// since changed isn't shown, but the next update starts from it, so a burst
/// of typing never lexes from scratch. Each analysis that lands names the
/// tokens of the text it analysed (`LiveTokens.named(by:)`). Typing never
/// waits for it.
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
    /// The newest text not yet lexed, and the newest analysis not yet applied.
    private var pending: SourceText?
    private var pendingAnalysis: DocumentAnalysis?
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

    /// An analysis landed: name the tokens of the text it analysed. Text is
    /// always brought up to date first, so an analysis of older text names
    /// nothing and is dropped; the next one names the newer text.
    func analysed(_ analysis: DocumentAnalysis) {
        pendingAnalysis = analysis
        guard !isRunning else { return }
        isRunning = true
        Task { await updatePending() }
    }

    private func updatePending() async {
        while pending != nil || pendingAnalysis != nil {
            if let source = pending {
                pending = nil
                base = await update(base, source)
                continue
            }
            if let analysis = pendingAnalysis {
                pendingAnalysis = nil
                if let tokens = base { base = await Self.name(tokens, by: analysis) }
            }
        }
        isRunning = false
        // Nothing newer is waiting: what was worked out describes the text.
        guard let base else { return }
        latest = base
        generation += 1
    }

    /// `tokens` named by `analysis`, or unchanged when it analysed other
    /// text: the comparison, the whole text, runs here, off the main actor.
    @concurrent
    private static func name(_ tokens: LiveTokens, by analysis: DocumentAnalysis) async -> LiveTokens {
        tokens.named(by: analysis)
    }
}
