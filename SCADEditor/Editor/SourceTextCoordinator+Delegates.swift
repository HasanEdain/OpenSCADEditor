import AppKit

/// What the text view and its storage tell the coordinator: the selection
/// moving and each edit, which every feature follows (folds, markers,
/// completion, placeholders, jumps), and the undo manager to use.
extension SourceTextCoordinator {

    // MARK: NSTextViewDelegate

    func undoManager(for view: NSTextView) -> UndoManager? {
        undoManager
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        if let textView {
            autoClosing.caretMoved(to: textView.selectedRange())
            // One selection opens the folds it reaches into, as a find match
            // does; several (Find All) open none.
            if !isSelectingLines, textView.selectedRanges.count == 1, foldState.reveal(textView.selectedRange()) {
                FoldLog.opened(because: "the selection \(textView.selectedRange()) reached into it")
                foldsChanged()
            }
        }
        caretMoved()
        lineNumbersCaretMoved()
        completionCaretMoved()
        placeholdersCaretMoved()
        symbolCaretMoved()
        closeDefinitionNote()
        colorViewport()
    }

    /// Typed text starts plain, never in the style of the token beside it;
    /// the live tokens color it a moment later.
    func textView(_ textView: NSTextView, shouldChangeTypingAttributes oldTypingAttributes: [String: Any] = [:],
                  toAttributes newTypingAttributes: [NSAttributedString.Key: Any] = [:]) -> [NSAttributedString.Key: Any] {
        theme.attributes(for: nil, font: appliedStyle?.font ?? EditorStyle.standard.font,
                               textColor: appliedStyle?.textColor ?? .textColor)
    }

    // MARK: NSTextStorageDelegate

    /// The exact characters changed, before the storage widens the edited
    /// range to whole paragraphs as it fixes attributes: what tracks
    /// positions closely (inserted closers, folds) moves with this.
    func textStorage(_ textStorage: NSTextStorage, willProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard editedMask.contains(.editedCharacters) else { return }
        // The finder hears of changes through the text view before them; a
        // text replaced from outside (opened, reverted) is heard of here.
        (textView as? SourceNSTextView)?.finder.noteClientStringWillChange()
        autoClosing.textEdited(in: editedRange, changeInLength: delta)
        placeholdersEdited(in: editedRange, changeInLength: delta)
        jumpHistory.textEdited(in: editedRange, changeInLength: delta)
        if foldState.textEdited(in: editedRange, changeInLength: delta) {
            FoldLog.opened(because: "an edit of \(editedRange) touched it")
            // Not inside the storage's editing: lay out again after it.
            Task { @MainActor in self.foldsChanged() }
        }
    }

    /// Every change to the characters reaches the document: typing, and undo
    /// and redo too, which change the storage without a text-did-change
    /// notification.
    func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard editedMask.contains(.editedCharacters) else { return }
        document.edited(textStorage.string)
        // The find bar's copy, which its background search reads: the same value.
        (textView as? SourceNSTextView)?.findClient.textChanged(document.text)
        lineMarkers.textEdited(in: editedRange, changeInLength: delta)
        if renderMarkers.textEdited(in: editedRange, changeInLength: delta) {
            // A render's marker on a line edited since goes.
            lineMarkers = LineMarkers(lineMarkers.markers.filter { $0.stage != .render }
                                      + renderMarkers.notRepeating(lineMarkers.messages))
        }
        markerRowsEdited(in: editedRange, changeInLength: delta, in: textStorage)
        isFeedCurrent = false
        lastEdit = NSMaxRange(editedRange)
        editCount += 1
        // Layout catches up with the edit after this; place markers, and number the lines, then.
        Task { @MainActor in
            self.placeMarkers()
            self.lineNumbersEdited()
        }
        completionTextEdited(inserted: delta > 0)
    }
}
