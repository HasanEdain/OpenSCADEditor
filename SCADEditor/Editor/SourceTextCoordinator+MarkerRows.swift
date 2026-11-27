import AppKit

/// The rows under lines whose markers don't fit after their text: display
/// attributes in the text storage (paragraph spacing the height of a row),
/// never characters, and never in undo. Changed only when the set of such
/// lines changes, so scrolling never relays out the text.
extension SourceTextCoordinator {

    /// Gives each line starting at an offset in `rows` the space under it
    /// that its marker needs, and takes it away from every other line;
    /// whether anything changed.
    @discardableResult
    func giveRows(to rows: [Int: CGFloat], in textView: NSTextView) -> Bool {
        let rounded = rows.mapValues { $0.rounded(.up) }
        guard rounded != markerRows, let storage = textView.textStorage else { return false }
        markerRows = rounded
        let text = storage.string as NSString
        let whole = NSRange(location: 0, length: text.length)
        storage.beginEditing()
        storage.removeAttribute(.paragraphStyle, range: whole)
        for (lineStart, height) in rounded where lineStart <= text.length {
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = height
            storage.addAttribute(.paragraphStyle, value: style,
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        storage.endEditing()
        return true
    }
}
