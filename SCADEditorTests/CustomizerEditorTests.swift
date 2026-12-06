import AppKit
import Testing
@testable import SCADEditor

/// The customizer's controls in the editor: each action written through the
/// text view as one undo step, a drag of many values included.
@MainActor
@Suite("Customizer edit — through the editor, one undo step per action", .timeLimit(.minutes(1)))
struct CustomizerEditorTests {

    private static let text = "width = 10; // [0:5:50]\ncube(width);\n"

    /// An editor and an undo manager grouping by run-loop pass, as the app's does.
    private func editor() -> (NSTextView, SourceTextCoordinator, UndoManager, CustomizerEditor, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: Self.text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let undo = UndoManager()
        coordinator.undoManager = undo
        let customizer = CustomizerEditor()
        coordinator.attachCustomizer(customizer)
        return (textView, coordinator, undo, customizer, window)
    }

    /// One event's worth of work, then the rest of its run-loop pass, which
    /// closes the undo group it opened, if it registered anything.
    private func event(_ undo: UndoManager, _ work: () -> Void) {
        work()
        RunLoop.current.run(until: Date())
    }

    @Test func aChoiceIsOneUndoStepAndReachesTheDocument() {
        let (textView, coordinator, undo, customizer, _) = editor()
        event(undo) { customizer.set("width", to: .number(25), phase: .whole) }
        #expect(textView.string == "width = 25; // [0:5:50]\ncube(width);\n")
        #expect(coordinator.document.text == textView.string)
        #expect(undo.undoActionName == "Set width")
        undo.undo()
        #expect(textView.string == Self.text)
    }

    @Test func aDragIsWrittenAsItMovesAndUndoneInOneStep() {
        let (textView, _, undo, customizer, _) = editor()
        for value in [15.0, 20, 25, 30] {
            event(undo) { customizer.set("width", to: .number(value), phase: .dragging) }
            #expect(textView.string.hasPrefix("width = \(Int(value));"))
        }
        event(undo) { customizer.set("width", to: .number(30), phase: .dragEnded) }
        #expect(textView.string.hasPrefix("width = 30;"))
        #expect(undo.canUndo)
        undo.undo()
        #expect(textView.string == Self.text)
        #expect(!undo.canUndo)
        undo.redo()
        #expect(textView.string.hasPrefix("width = 30;"))
    }

    @Test func theCaretStaysOnItsTextWhenAValueBeforeItGrows() {
        let (textView, _, undo, customizer, _) = editor()
        let cube = (Self.text as NSString).range(of: "cube").location
        textView.setSelectedRange(NSRange(location: cube, length: 4))
        event(undo) { customizer.set("width", to: .number(100), phase: .whole) }
        #expect((textView.string as NSString).substring(with: textView.selectedRange()) == "cube")
    }

    @Test func aParameterNoLongerInTheFileWritesNothing() {
        let (textView, _, undo, customizer, _) = editor()
        event(undo) { customizer.set("depth", to: .number(3), phase: .whole) }
        #expect(textView.string == Self.text)
        #expect(!undo.canUndo)
    }
}
