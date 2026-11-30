import AppKit

/// Tab inserts spaces to the next tab stop when Settings says so (the
/// default), in place of a tab, unless it accepted a completion or moved
/// between placeholders first. Typed through the text view, the spaces are
/// one undo step, as a tab would be; the file's own tabs are never
/// rewritten (`ENGINEERING_LOCAL.md`).
extension SourceTextCoordinator {

    /// Tab, as spaces; `false` lets the text view insert a tab.
    func softTabCommand(_ selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.insertTab(_:)), tabInsertsSpaces,
              let textView, textView.isEditable else { return false }
        let selection = textView.selectedRange()
        let column = TabStops.column(at: selection.location, in: textView.string as NSString, width: tabWidth)
        textView.insertText(TabStops.spaces(at: column, width: tabWidth), replacementRange: selection)
        return true
    }
}
