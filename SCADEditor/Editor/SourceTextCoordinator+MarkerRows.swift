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
        let base = baseParagraphStyle
        for lineStart in markerRows.keys where rounded[lineStart] == nil && lineStart <= text.length {
            storage.addAttribute(.paragraphStyle, value: base,
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        for (lineStart, height) in rounded where markerRows[lineStart] != height && lineStart <= text.length {
            storage.addAttribute(.paragraphStyle, value: paragraphStyle(spacing: height),
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        storage.endEditing()
        markerRows = rounded
        return true
    }

    /// The text changed over `editedRange` (its new extent) by `delta`: rows
    /// of lines after the edit move with them; a row of an edited paragraph
    /// is taken away (its line may no longer be the marked one) until
    /// markers are placed again, and the edited paragraphs get the base
    /// style, so pasted or restored text has the tab stops shown now.
    /// Display attributes only, never undo.
    func markerRowsEdited(in editedRange: NSRange, changeInLength delta: Int, in storage: NSTextStorage) {
        let text = storage.string as NSString
        let oldEnd = editedRange.location + editedRange.length - delta
        let start = min(editedRange.location, text.length)
        let edited = text.paragraphRange(for: NSRange(location: start, length: min(editedRange.length, text.length - start)))
        var moved: [Int: CGFloat] = [:]
        for (lineStart, height) in markerRows where lineStart >= oldEnd || lineStart < edited.location {
            moved[lineStart >= oldEnd ? lineStart + delta : lineStart] = height
        }
        storage.addAttribute(.paragraphStyle, value: baseParagraphStyle, range: edited)
        markerRows = moved
    }
}
