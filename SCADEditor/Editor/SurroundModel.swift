import Foundation
import Observation

/// The Surround With… popover's state: what it would wrap, or why nothing,
/// and the modules offered for the name typed, one of them chosen
/// (`CompletionSession`, as the completion list keeps it).
@Observable
final class SurroundModel {

    /// What it wraps, as a short line of its text; `nil` when refused.
    let wrapped: String?
    /// Why nothing can be wrapped; `nil` when something can.
    let refusal: SurroundRefusal?
    var filter = "" {
        didSet { session = CompletionSession(items: candidates(filter), wordStart: 0, keeping: session?.selectedItem) }
    }
    private(set) var session: CompletionSession?
    /// Whether the popover has finished showing, so the view can place its focus after it.
    var hasShown = false
    @ObservationIgnored let candidates: (String) -> [CompletionItem]
    @ObservationIgnored var commit: (CompletionItem) -> Void = { _ in }
    @ObservationIgnored var cancel: () -> Void = {}

    init(wrapped: String?, refusal: SurroundRefusal?, candidates: @escaping (String) -> [CompletionItem]) {
        self.wrapped = wrapped
        self.refusal = refusal
        self.candidates = candidates
        session = refusal == nil ? CompletionSession(items: candidates(""), wordStart: 0) : nil
    }

    /// The popover for a target, or for why there is none.
    convenience init(_ found: Result<SurroundTarget, SurroundRefusal>, source: SourceText,
                     candidates: @escaping (String) -> [CompletionItem]) {
        switch found {
        case .success(let target): self.init(wrapped: Self.summary(of: target, in: source), refusal: nil, candidates: candidates)
        case .failure(let refusal): self.init(wrapped: nil, refusal: refusal, candidates: candidates)
        }
    }

    /// What the popover says under the list: what it wraps, or why it can't.
    var status: String {
        if let refusal { return refusal.message }
        if session == nil { return "No module that takes children starts with `\(filter)`" }
        return "Wraps `\(wrapped ?? "")`"
    }

    var canSurround: Bool { refusal == nil && session?.selectedItem != nil }

    func move(by step: Int) {
        session?.move(by: step)
    }

    func accept(_ item: CompletionItem? = nil) {
        guard refusal == nil, let chosen = item ?? session?.selectedItem else { return }
        commit(chosen)
    }

    /// The target's first line, trimmed, with `…` when there is more.
    static func summary(of target: SurroundTarget, in source: SourceText) -> String {
        let text = source.string(in: target.range)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        let first = lines.first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        let short = first.count > summaryLength ? String(first.prefix(summaryLength)) + "…" : first
        return lines.count > 1 && !short.hasSuffix("…") ? short + " …" : short
    }

    private static let summaryLength = 40
}
