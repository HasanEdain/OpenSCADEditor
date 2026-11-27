import AppKit

/// Connects a text view to its document: hands the text view the
/// document's undo manager, so typing undoes and redoes through it (a typed
/// run is one step, as the text view coalesces typing) and SwiftUI knows to
/// save; passes each edit to the document; shows text replaced from outside;
/// and applies the editor style.
final class SourceTextCoordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {

    let document: SCADDocument
    /// The window's undo manager, which SwiftUI gives the document.
    var undoManager: UndoManager?
    private(set) weak var textView: NSTextView?
    private var shownRevision: Int?
    private var appliedStyle: EditorStyle?

    init(document: SCADDocument) {
        self.document = document
    }

    func attach(_ textView: NSTextView) {
        self.textView = textView
        textView.delegate = self
        textView.textStorage?.delegate = self
    }

    /// Shows the document's text when it was replaced from outside (not by
    /// undo: setting the text directly registers nothing), and the style
    /// when it changed.
    func update(revision: Int, style: EditorStyle) {
        guard let textView else { return }
        if revision != shownRevision {
            shownRevision = revision
            textView.string = document.text
        }
        if style != appliedStyle {
            appliedStyle = style
            apply(style, to: textView)
        }
    }

    private func apply(_ style: EditorStyle, to textView: NSTextView) {
        let font = style.font
        textView.font = font
        textView.textColor = style.textColor
        textView.backgroundColor = style.backgroundColor
        textView.insertionPointColor = style.insertionPointColor
        textView.typingAttributes = [.font: font, .foregroundColor: style.textColor]
    }

    // MARK: NSTextViewDelegate

    func undoManager(for view: NSTextView) -> UndoManager? {
        undoManager
    }

    // MARK: NSTextStorageDelegate

    /// Every change to the characters reaches the document: typing, and undo
    /// and redo too, which change the storage without a text-did-change
    /// notification.
    func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard editedMask.contains(.editedCharacters) else { return }
        document.edited(textStorage.string)
    }
}
