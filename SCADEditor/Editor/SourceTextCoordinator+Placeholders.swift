import AppKit

/// The placeholders of a call just completed (`Placeholders`): the first is
/// selected, Tab and Shift-Tab select the next and previous, typing over
/// one fills it, and moving the caret out of the call ends them. Each is
/// drawn as a rounded token beneath the text (`PlaceholderTokensView`).
extension SourceTextCoordinator {

    /// After accepting a completion: the call's placeholders, the first selected.
    func placeCall(_ insertion: CompletionInsertion, at location: Int) {
        guard let textView else { return }
        placeholders = Placeholders(insertion, at: location)
        if let first = placeholders?.next(after: NSRange(location: location, length: 0)) {
            textView.setSelectedRange(first)
        } else {
            textView.setSelectedRange(NSRange(location: location + (insertion.text as NSString).length, length: 0))
        }
        drawPlaceholders()
    }

    /// Tab and Shift-Tab while there are placeholders; `false` lets the text view have the key.
    func placeholderCommand(_ selector: Selector) -> Bool {
        guard let textView, let placeholders else { return false }
        let target: NSRange?
        switch selector {
        case #selector(NSResponder.insertTab(_:)): target = placeholders.next(after: textView.selectedRange())
        case #selector(NSResponder.insertBacktab(_:)): target = placeholders.previous(before: textView.selectedRange())
        default: return false
        }
        guard let target else { return false }
        textView.setSelectedRange(target)
        return true
    }

    /// Typing over a selected placeholder replaces it, never wraps it in a bracket.
    func isReplacingPlaceholder(_ range: NSRange) -> Bool {
        placeholders?.isPlaceholder(range) ?? false
    }

    func placeholdersEdited(in range: NSRange, changeInLength delta: Int) {
        guard placeholders != nil else { return }
        placeholders?.textEdited(in: range, changeInLength: delta)
        if placeholders?.isEmpty == true { endPlaceholders() }
    }

    /// The caret moved: out of the call, the placeholders end.
    func placeholdersCaretMoved() {
        guard let placeholders, let textView else { return }
        let selection = textView.selectedRange()
        if !placeholders.holds(selection.location) || !placeholders.holds(NSMaxRange(selection)) { endPlaceholders() }
    }

    func endPlaceholders() {
        placeholders = nil
        drawPlaceholders()
    }

    /// The tokens where the placeholders are drawn now.
    func drawPlaceholders() {
        guard let textView else { return }
        if placeholderTokens.superview == nil, placeholders != nil {
            textView.addSubview(placeholderTokens, positioned: .below, relativeTo: nil)
        }
        placeholderTokens.frame = textView.bounds
        placeholderTokens.tokens = placeholders?.ranges.flatMap { textView.segmentRects(for: $0) } ?? []
    }
}
