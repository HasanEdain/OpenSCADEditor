import AppKit
import Testing
@testable import SCADEditor

/// `{` before a statement in the editor: typed through the text view, the
/// wrap reaches the document and one undo takes it back with the `{`.
@MainActor
@Suite("Brace wrap — typed in the editor, one undo step", .timeLimit(.minutes(1)))
struct BraceWrapEditorTests {

    private func editor(_ text: String, tabInsertsSpaces: Bool = true) -> (NSTextView, SourceTextCoordinator, UndoManager, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard, tabInsertsSpaces: tabInsertsSpaces)
        let undo = UndoManager()
        coordinator.undoManager = undo
        return (textView, coordinator, undo, window)
    }

    private func typeBrace(at location: Int, in textView: NSTextView) {
        textView.setSelectedRange(NSRange(location: location, length: 0))
        textView.insertText("{", replacementRange: textView.selectedRange())
    }

    @Test func itWrapsAndOneUndoTakesBackTheBraceAndTheWrap() {
        let original = "translate([1, 0, 0]) cube(1);\n"
        let (textView, coordinator, undo, _) = editor(original)
        typeBrace(at: 21, in: textView)
        let wrapped = "translate([1, 0, 0]) {\n    cube(1);\n}\n"
        #expect(textView.string == wrapped)
        #expect(coordinator.document.text == wrapped)
        #expect(textView.selectedRange() == NSRange(location: 22, length: 0))
        undo.undo()
        #expect(textView.string == original)
        #expect(coordinator.document.text == original)
        undo.redo()
        #expect(textView.string == wrapped)
    }

    /// The README's way: the transform typed before the statement, then `{`.
    @Test func aTransformTypedBeforeAStatementThenBraceWrapsIt() {
        let (textView, coordinator, _, _) = editor("cube(10);")
        // One group per keystroke run, as events give the app; the text view
        // also merges a run of typing into one step, so that is broken too,
        // and the undo checks the wrap alone.
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        coordinator.undoManager = grouped
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        grouped.beginUndoGrouping()
        for character in "rotate([0, 0, 45]) " {
            textView.insertText(String(character), replacementRange: textView.selectedRange())
        }
        grouped.endUndoGrouping()
        #expect(textView.string == "rotate([0, 0, 45]) cube(10);")
        textView.breakUndoCoalescing()
        grouped.beginUndoGrouping()
        textView.insertText("{", replacementRange: textView.selectedRange())
        grouped.endUndoGrouping()
        #expect(textView.string == "rotate([0, 0, 45]) {\n    cube(10);\n}")
        grouped.undo()
        #expect(textView.string == "rotate([0, 0, 45]) cube(10);")
    }

    @Test func withTabsTheLevelIsATab() {
        let (textView, _, _, _) = editor("cube(1);", tabInsertsSpaces: false)
        typeBrace(at: 0, in: textView)
        #expect(textView.string == "{\n\tcube(1);\n}")
    }

    @Test func elsewhereItPairsAsBefore() {
        let (textView, _, undo, _) = editor("a = 1;\n")
        typeBrace(at: 7, in: textView)
        #expect(textView.string == "a = 1;\n{}")
        undo.undo()
        #expect(textView.string == "a = 1;\n")
    }

    @Test func aStatementTypedJustNowIsReadFromTheTextShown() {
        let (textView, _, _, _) = editor("")
        for character in "cube(1);" { textView.insertText(String(character), replacementRange: textView.selectedRange()) }
        typeBrace(at: 0, in: textView)
        #expect(textView.string == "{\n    cube(1);\n}")
    }
}
