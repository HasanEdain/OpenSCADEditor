import AppKit

/// Every paragraph's tab stops, from Settings' tab width (`TabStops`): a
/// display attribute in the text storage, never a character and never in
/// undo, as the view's default paragraph style reaches only text typed
/// after it. A marked line's row (`giveRows`) is this style with spacing.
extension SourceTextCoordinator {

    /// The paragraph style every line has: its tab stops.
    var baseParagraphStyle: NSParagraphStyle {
        TabStops.paragraphStyle(width: tabWidth, font: appliedStyle?.font ?? EditorStyle.standard.font)
    }

    /// The base style with `spacing` under the paragraph, for a marked line's row.
    func paragraphStyle(spacing: CGFloat) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.setParagraphStyle(baseParagraphStyle)
        style.paragraphSpacing = spacing
        return style
    }

    /// Sets the base style on the whole text, its marked lines keeping their
    /// rows, and on what is typed next: when the text, the font or the tab
    /// width changes.
    func styleParagraphs() {
        guard let textView, let storage = textView.textStorage else { return }
        let base = baseParagraphStyle
        textView.defaultParagraphStyle = base
        textView.typingAttributes[.paragraphStyle] = base
        let text = storage.string as NSString
        storage.beginEditing()
        storage.addAttribute(.paragraphStyle, value: base, range: NSRange(location: 0, length: text.length))
        for (lineStart, height) in markerRows where lineStart <= text.length {
            storage.addAttribute(.paragraphStyle, value: paragraphStyle(spacing: height),
                                 range: text.paragraphRange(for: NSRange(location: lineStart, length: 0)))
        }
        storage.endEditing()
    }
}
