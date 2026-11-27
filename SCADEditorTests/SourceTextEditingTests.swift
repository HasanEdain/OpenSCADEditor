import AppKit
import Testing
@testable import SCADEditor

/// The editor's text view edits the document through the document's undo
/// manager, shows text replaced from outside without registering an undo,
/// and restyles when the style is replaced.
@MainActor
@Suite("Editing — undo through the document, live style")
struct SourceTextEditingTests {

    /// Long enough for one turn of the run loop.
    private static let eventTurn: TimeInterval = 0.01

    /// A document in a text view, its undo manager grouping by event as the
    /// app's does.
    private func editor(_ text: String = "") -> (SCADDocument, NSTextView, UndoManager, SourceTextCoordinator) {
        let document = SCADDocument(text: text)
        let textView = NSTextView(usingTextLayoutManager: true)
        textView.isRichText = false
        textView.allowsUndo = true
        let undoManager = UndoManager()
        let coordinator = SourceTextCoordinator(document: document)
        coordinator.attach(textView)
        coordinator.undoManager = undoManager
        coordinator.update(revision: document.revision, style: .standard)
        return (document, textView, undoManager, coordinator)
    }

    /// Types `characters` as separate key presses, each its own event: the
    /// run loop turns after each, which ends the undo manager's group for it.
    private func type(_ characters: String, into textView: NSTextView, _ undoManager: UndoManager) {
        for character in characters.map(String.init) {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                               windowNumber: 0, context: nil, characters: character,
                                               charactersIgnoringModifiers: character, isARepeat: false, keyCode: 0)
            else {
                Issue.record("couldn't make a key event for \(character)")
                return
            }
            textView.keyDown(with: event)
            RunLoop.main.run(until: .now.addingTimeInterval(Self.eventTurn))
        }
    }

    @Test func typingReachesTheDocumentAndUndoesAsOneStep() {
        let (document, textView, undoManager, _) = editor()
        type("cube", into: textView, undoManager)
        #expect(document.text == "cube")
        #expect(undoManager.canUndo)
        undoManager.undo()
        #expect(textView.string.isEmpty)
        #expect(document.text.isEmpty)
        undoManager.redo()
        #expect(document.text == "cube")
    }

    @Test func openedTextIsShownWithoutAnUndoStep() async throws {
        let (document, textView, undoManager, coordinator) = editor()
        try await document.apply(snapshot: "sphere(1);", previous: nil)
        coordinator.update(revision: document.revision, style: .standard)
        #expect(textView.string == "sphere(1);")
        #expect(!undoManager.canUndo)
    }

    @Test func replacingTheStyleRestylesTheText() {
        let (_, textView, _, coordinator) = editor("cube(1);")
        var large = EditorStyle.standard
        large.size = 30
        large.textColor = .systemBlue
        coordinator.update(revision: 0, style: large)
        #expect(textView.font?.pointSize == 30)
        #expect(textView.textColor == .systemBlue)
        #expect(textView.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont == textView.font)
    }

    @Test func aMissingFontFamilyFallsBackToTheSystemMonospacedFont() {
        var style = EditorStyle.standard
        style.family = "No Such Font Family"
        style.size = 17
        #expect(style.font == NSFont.monospacedSystemFont(ofSize: 17, weight: .regular))
        style.isItalic = true
        style.family = "Menlo"
        #expect(NSFontManager.shared.traits(of: style.font).contains(.italicFontMask))
    }
}
