import AppKit

/// Typing brackets and quotes (`AutoClosing`): each keystroke it changes is
/// made through the text view (`insertText(_:replacementRange:)`), so it
/// reaches the document and undoes as one step with the character typed.
extension SourceTextCoordinator {

    func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString string: String?) -> Bool {
        guard !isAutoClosing, let string, !isReplacingPlaceholder(range) else { return true }
        let text = textView.string as NSString
        let selection = textView.selectedRange()
        let edit: AutoClosing.Edit?
        if string.isEmpty {
            edit = autoClosing.deleting(range, selection: selection, in: text)
        } else {
            guard range == selection else { return true }
            edit = autoClosing.typing(string, selection: selection, in: text,
                                      inStringOrComment: isInStringOrComment(at: selection.location, in: textView))
        }
        guard let edit else { return true }
        apply(edit, typed: string, in: textView)
        return false
    }

    private func apply(_ edit: AutoClosing.Edit, typed: String, in textView: NSTextView) {
        switch edit {
        case .moveCaret(let location):
            textView.setSelectedRange(NSRange(location: location, length: 0))
        case .replace(let range, let text, let selection):
            isAutoClosing = true
            textView.insertText(text, replacementRange: range)
            isAutoClosing = false
            textView.setSelectedRange(selection)
            // A pair typed at the caret, not a wrap or a deletion, is one to step past.
            if !typed.isEmpty, selection.length == 0 { autoClosing.inserted(openerAt: range.location) }
        }
    }

    /// From the live tokens while they are of the text shown; otherwise,
    /// mid-typing, from the same lexer run on the text now.
    private func isInStringOrComment(at location: Int, in textView: NSTextView) -> Bool {
        let tokens: LiveTokens
        if let live = liveTokens, tokensMatchEditCount == editCount {
            tokens = live
        } else {
            tokens = LiveTokens(SourceText(textView.string))
        }
        guard let offset = tokens.source.offset(utf16: location) else { return false }
        return tokens.isInStringOrComment(at: offset.utf8)
    }
}
