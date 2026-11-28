import AppKit
import Testing
@testable import SCADEditor

/// Auto-closing in the editor: typed through the text view, each change
/// reaches the document and undoes as one step with the character typed.
@MainActor
@Suite("Auto-closing — typed in the editor, one undo step each", .timeLimit(.minutes(1)))
struct AutoClosingEditorTests {

    private func editor(_ text: String) -> (NSTextView, SourceTextCoordinator, UndoManager, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let undo = UndoManager()
        coordinator.undoManager = undo
        return (textView, coordinator, undo, window)
    }

    private func type(_ text: String, in textView: NSTextView) {
        for character in text { textView.insertText(String(character), replacementRange: textView.selectedRange()) }
    }

    @Test func typingAnOpenerInsertsItsCloserAndOneUndoRemovesBoth() {
        let (textView, coordinator, undo, _) = editor("cube")
        textView.setSelectedRange(NSRange(location: 4, length: 0))
        type("(", in: textView)
        #expect(textView.string == "cube()")
        #expect(textView.selectedRange() == NSRange(location: 5, length: 0))
        #expect(coordinator.document.text == "cube()")
        undo.undo()
        #expect(textView.string == "cube")
        #expect(coordinator.document.text == "cube")
    }

    @Test func typingThroughThePairStepsPastTheCloser() {
        let (textView, _, _, _) = editor("")
        type("cube(10);", in: textView)
        #expect(textView.string == "cube(10);")
    }

    /// On a line with more after it, the storage widens its edited range to
    /// the paragraph's end; the inserted closer is tracked from the exact edit.
    @Test func aPairOnAnInnerLineIsSteppedPast() {
        let (textView, _, _, _) = editor("\nnext();\n")
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        type("cube(10);", in: textView)
        #expect(textView.string == "cube(10);\nnext();\n")
    }

    @Test func nestedPairsCloseAndStepOutInTurn() {
        let (textView, _, _, _) = editor("")
        type("a = [[1]];", in: textView)
        #expect(textView.string == "a = [[1]];")
    }

    @Test func aStringClosesAndItsQuoteIsSteppedPast() {
        let (textView, _, _, _) = editor("")
        type("s = \"lid\";", in: textView)
        #expect(textView.string == "s = \"lid\";")
    }

    @Test func nothingClosesInsideACommentOrString() {
        let (textView, _, _, _) = editor("// \n")
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        type("(", in: textView)
        #expect(textView.string == "// (\n")
    }

    @Test func deleteBetweenAnInsertedPairRemovesBoth() {
        let (textView, coordinator, _, _) = editor("cube")
        textView.setSelectedRange(NSRange(location: 4, length: 0))
        type("(", in: textView)
        textView.deleteBackward(nil)
        #expect(textView.string == "cube")
        #expect(coordinator.document.text == "cube")
    }

    @Test func aSelectionIsWrappedAndOneUndoUnwrapsIt() {
        let (textView, _, undo, _) = editor("a = b+c;")
        textView.setSelectedRange(NSRange(location: 4, length: 3))
        type("(", in: textView)
        #expect(textView.string == "a = (b+c);")
        #expect(textView.selectedRange() == NSRange(location: 5, length: 3))
        undo.undo()
        #expect(textView.string == "a = b+c;")
    }

    @Test func aCloserTypedAfterLeavingThePairIsTyped() {
        let (textView, _, _, _) = editor("")
        type("f(", in: textView)
        textView.setSelectedRange(NSRange(location: 0, length: 0))   // the caret leaves
        textView.setSelectedRange(NSRange(location: 2, length: 0))   // and comes back
        type(")", in: textView)
        #expect(textView.string == "f())")
    }
}
