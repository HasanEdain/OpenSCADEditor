import AppKit

/// The rows under lines whose markers don't fit after their text: display
/// attributes in the text storage (paragraph spacing the height of a row),
/// never characters, and never in undo. Changed only when the set of such
/// lines changes, so scrolling never relays out the text.
extension SourceTextCoordinator {

    /// Gives each line starting at an offset in `rows` the space under it
    /// that its marker needs, and takes it away from lines no longer in it:
    /// only the lines that changed, since changing a paragraph's style makes
    /// TextKit lay it out again. Whether anything changed.
    @discardableResult
    func giveRows(to rows: [Int: CGFloat], in textView: NSTextView) -> Bool {
        let rounded = rows.mapValues { $0.rounded(.up) }
        guard rounded != markerRows, let storage = textView.textStorage else { return false }
        let text = storage.string as NSString
        storage.beginEditing()
        for lineStart in markerRows.keys where rounded[lineStart] == nil && lineStart <= text.length {
            storage.removeAttribute(.paragraphStyle, range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        for (lineStart, height) in rounded where markerRows[lineStart] != height && lineStart <= text.length {
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = height
            storage.addAttribute(.paragraphStyle, value: style,
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        storage.endEditing()
        markerRows = rounded
        return true
    }

    /// The text changed over `editedRange` (its new extent) by `delta`: rows
    /// of lines after the edit move with them; a row of the edited paragraph
    /// is taken away (its line may no longer be the marked one) until
    /// markers are placed again. Display attributes only, never undo.
    func markerRowsEdited(in editedRange: NSRange, changeInLength delta: Int, in storage: NSTextStorage) {
        let text = storage.string as NSString
        let oldEnd = editedRange.location + editedRange.length - delta
        let edited = text.paragraphRange(for: NSRange(location: min(editedRange.location, text.length), length: 0))
        var moved: [Int: CGFloat] = [:]
        var editedHadRow = false
        for (lineStart, height) in markerRows {
            if lineStart >= oldEnd {
                moved[lineStart + delta] = height
            } else if lineStart >= edited.location {
                editedHadRow = true
            } else {
                moved[lineStart] = height
            }
        }
        if editedHadRow { storage.removeAttribute(.paragraphStyle, range: edited) }
        markerRows = moved
    }
}
