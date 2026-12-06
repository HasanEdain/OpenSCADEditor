import Foundation

/// What Surround With… writes: the target replaced by a call of the module
/// chosen, its arguments as placeholders (`CompletionInsertion`), and a
/// block holding the target, laid out as typing `{` lays it out
/// (`BraceWrap.layout`). Offsets are UTF-16, in the text analysed.
nonisolated struct SurroundPlan: Equatable, Sendable {

    /// The text replaced, and what replaces it.
    let range: NSRange
    let text: String
    /// The call, from the replacement's start: its placeholders.
    let call: CompletionInsertion
    /// Where the caret goes when the call has no placeholder: after the `{`.
    let caret: Int

    static let actionName = "Surround With"

    /// The plan wrapping `target` in a call of `item`, one level being `indent`.
    static func make(wrapping target: SurroundTarget, in item: CompletionItem, resolution: ScopeResolution,
                     indent: String) -> SurroundPlan? {
        guard let tree = resolution.trees[resolution.file] else { return nil }
        let call = CompletionInsertion.make(for: item, resolution: resolution, callFollows: false)
        let opening = call.text + " "
        guard let (range, text) = BraceWrap.layout(from: target.range.start, to: target.range.end, opening: opening,
                                                    in: tree, indent: indent) else { return nil }
        return SurroundPlan(range: range, text: text, call: call,
                            caret: range.location + (opening as NSString).length + 1)
    }
}
