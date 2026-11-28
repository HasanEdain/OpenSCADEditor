import AppKit

/// The rows under lines whose markers don't fit after their text: display
/// attributes in the text storage (paragraph spacing the height of a row, on
/// the style's shared line height, `EditorStyle+LineHeight`),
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
        let editor = appliedStyle ?? .standard
        let base = editor.paragraphStyle()
        for lineStart in markerRows.keys where rounded[lineStart] == nil && lineStart <= text.length {
            storage.addAttribute(.paragraphStyle, value: base,
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        for (lineStart, height) in rounded where markerRows[lineStart] != height && lineStart <= text.length {
            storage.addAttribute(.paragraphStyle, value: editor.paragraphStyle(spacing: height),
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
        if editedHadRow { storage.addAttribute(.paragraphStyle, value: (appliedStyle ?? .standard).paragraphStyle(), range: edited) }
        markerRows = moved
    }

    /// Gives every line the style's line height, taking marker rows away:
    /// for a new style or a text replaced from outside. Rows are given again
    /// as markers are placed.
    func applyLineHeight(to storage: NSTextStorage) {
        let whole = NSRange(location: 0, length: (storage.string as NSString).length)
        storage.addAttribute(.paragraphStyle, value: (appliedStyle ?? .standard).paragraphStyle(), range: whole)
        markerRows = [:]
    }
}
