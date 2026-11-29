import AppKit

/// How a refactoring changes the text: every range replaced through the
/// text view, as one undo step named for it, the selection put back by
/// undo (`ENGINEERING_LOCAL.md`).
extension SourceTextCoordinator {

    /// Replaces each of `ranges` (UTF-16, in the text shown) with its text in
    /// `texts`, as one undo step called `actionName`, then selects what
    /// `selecting` gives for the selection before; `false`, changing
    /// nothing, if the text view refuses the change.
    func replace(_ ranges: [NSRange], with texts: [String], actionName: String,
                 selecting: (NSRange) -> NSRange) -> Bool {
        guard let textView, ranges.count == texts.count else { return false }
        let selection = textView.selectedRange()
        textView.breakUndoCoalescing()
        // Registered before the text's own undo, so undoing runs it after: the selection comes back where it was.
        textView.undoManager?.registerUndo(withTarget: textView) { $0.setSelectedRange(selection) }
        textView.undoManager?.setActionName(actionName)
        guard textView.shouldChangeText(inRanges: ranges.map { NSValue(range: $0) }, replacementStrings: texts) else {
            return false
        }
        textView.textStorage?.beginEditing()
        // From the end back, so each range is still where it was worked out; at a tie the longer first.
        for (range, text) in zip(ranges, texts).sorted(by: { ($0.0.location, NSMaxRange($0.0)) > ($1.0.location, NSMaxRange($1.0)) }) {
            textView.textStorage?.replaceCharacters(in: range, with: text)
        }
        textView.textStorage?.endEditing()
        textView.didChangeText()
        textView.setSelectedRange(selecting(selection))
        return true
    }
}
