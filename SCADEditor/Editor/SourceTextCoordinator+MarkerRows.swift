import AppKit

/// The rows under lines whose markers don't fit after their text: display
/// attributes in the text storage (paragraph spacing the height of a row),
/// never characters, and never in undo. Changed only when the set of such
/// lines changes, so scrolling never relays out the text.
extension SourceTextCoordinator {

    /// Gives each line starting at an offset in `lines` a row under it, and
    /// takes the rows away from every other line; whether anything changed.
    @discardableResult
    func giveRows(to lines: Set<Int>, in textView: NSTextView) -> Bool {
        guard lines != markerRowLines, let storage = textView.textStorage, let font = textView.font else { return false }
        markerRowLines = lines
        let text = storage.string as NSString
        let whole = NSRange(location: 0, length: text.length)
        let rowHeight = ceil(font.ascender - font.descender + font.leading)
        storage.beginEditing()
        storage.removeAttribute(.paragraphStyle, range: whole)
        for lineStart in lines where lineStart <= text.length {
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = rowHeight
            storage.addAttribute(.paragraphStyle, value: style,
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        storage.endEditing()
        return true
    }
}
