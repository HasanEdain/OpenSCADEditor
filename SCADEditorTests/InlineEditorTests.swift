import AppKit
import Testing
@testable import SCADEditor

/// Inline in the editor: made at once through the text view as one undo
/// step, a refusal shown as a note, and the context menu's Inline on a variable.
@MainActor
@Suite("Inline — in the editor", .serialized, .timeLimit(.minutes(1)))
final class InlineEditorTests {

    private let editor = CompletionHarness()
    private static let text = "w = 1 + 2;\nx = w * 3;\ncube(w);\necho(x);\n"
    private static let inlined = "x = (1 + 2) * 3;\ncube(1 + 2);\necho(x);\n"

    private func caret(on part: String, plus offset: Int = 0) {
        let range = (editor.textView.string as NSString).range(of: part)
        editor.textView.setSelectedRange(NSRange(location: range.location + offset, length: 0))
    }

    @Test func inliningIsOneUndoStepSelectingTheFirstValue() {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        grouped.beginUndoGrouping()
        editor.start(Self.text)
        grouped.endUndoGrouping()
        caret(on: "w)")
        let selection = editor.textView.selectedRange()
        grouped.beginUndoGrouping()
        editor.coordinator.inline()
        grouped.endUndoGrouping()
        #expect(editor.textView.string == Self.inlined)
        #expect(editor.coordinator.document.text == editor.textView.string)
        #expect(editor.selectedText == "(1 + 2)")
        grouped.undo()
        #expect(editor.textView.string == Self.text)
        #expect(editor.textView.selectedRange() == selection)
        #expect(grouped.redoActionName == SourceTextCoordinator.inlineActionName)
    }

    @Test func aRefusalIsANoteAndChangesNothing() {
        editor.start("w = 1;\nw = 2;\ncube(w);\n")
        caret(on: "w)")
        editor.coordinator.inline()
        #expect(editor.textView.string == "w = 1;\nw = 2;\ncube(w);\n")
        #expect(editor.coordinator.definitionNote == InlineRefusal.reassigned(name: "w", lines: [1, 2]).message)
    }

    /// The note sits at the caret: anchored on the caret's line in the text
    /// view, not at a screen position taken for a view one.
    @Test func theNoteIsAnchoredAtTheCaret() throws {
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        editor.start("w = 1;\nw = 2;\n\n\n\ncube(w);\n")
        caret(on: "w)")
        editor.coordinator.inline()
        let popover = try #require(editor.coordinator.definitionPopover)
        let line = try #require(editor.textView.segmentRects(for: NSRange(location: editor.textView.selectedRange().location,
                                                                          length: 1)).first)
        #expect(editor.textView.bounds.contains(popover.positioningRect), "\(popover.positioningRect)")
        #expect(abs(popover.positioningRect.midY - line.midY) < line.height, "\(popover.positioningRect) vs line \(line)")
        popover.close()
    }

    /// A caret scrolled out of view is brought back into it, so the note
    /// points at a place in the window, not off its edge.
    @Test func aCaretOutOfViewIsScrolledToForTheNote() throws {
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        editor.start("w = 1;\nw = 2;\ncube(w);\n" + String(repeating: "cube(1);\n", count: 400))
        caret(on: "w)")
        let caret = editor.textView.selectedRange()
        editor.textView.scrollRangeToVisible(NSRange(location: (editor.textView.string as NSString).length, length: 0))
        editor.textView.layoutSubtreeIfNeeded()
        let caretCharacter = NSRange(location: caret.location, length: 1)
        #expect(editor.textView.segmentRects(for: caretCharacter).allSatisfy { !editor.textView.visibleRect.intersects($0) })
        editor.coordinator.inline()
        let popover = try #require(editor.coordinator.definitionPopover)
        let line = try #require(editor.textView.segmentRects(for: caretCharacter).first)
        #expect(editor.textView.visibleRect.intersects(popover.positioningRect),
                "\(popover.positioningRect) outside \(editor.textView.visibleRect)")
        #expect(abs(popover.positioningRect.midY - line.midY) < line.height, "\(popover.positioningRect) vs line \(line)")
        popover.close()
    }

    /// Where the note is drawn on screen, not only the rect it was given: a
    /// file scrolled to its end, the caret in view near the bottom (a note
    /// there showed 19 lines higher, in the owner's model).
    @Test func theNoteIsDrawnAtTheCaretInAFileScrolledToItsEnd() async throws {
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        editor.start(String(repeating: "cube(1);\n", count: 60) + "    sphere(2);\n}\n")
        let text = editor.textView.string as NSString
        editor.textView.setSelectedRange(NSRange(location: text.range(of: "sphere").location, length: 0))
        editor.textView.scrollRangeToVisible(NSRange(location: text.length, length: 0))
        try await Task.sleep(for: .milliseconds(200))
        editor.coordinator.inline()                                                  // `sphere` isn't a variable
        let popover = try #require(editor.coordinator.definitionPopover)
        try await Task.sleep(for: .milliseconds(200))
        let caretCharacter = NSRange(location: editor.textView.selectedRange().location, length: 1)
        let line = try #require(editor.textView.segmentRects(for: caretCharacter).first)
        let lineOnScreen = try #require(editor.window.convertToScreen(editor.textView.convert(line, to: nil)) as NSRect?)
        let noteOnScreen = try #require(popover.contentViewController?.view.window?.frame)
        let gap = min(abs(noteOnScreen.minY - lineOnScreen.minY), abs(noteOnScreen.maxY - lineOnScreen.maxY),
                      abs(noteOnScreen.minY - lineOnScreen.maxY), abs(noteOnScreen.maxY - lineOnScreen.minY))
        #expect(gap < line.height * 2, """
            note \(noteOnScreen) vs caret's line \(lineOnScreen); anchor \(popover.positioningRect), \
            line \(line), visible \(editor.textView.visibleRect), window \(editor.window.frame)
            """)
        popover.close()
    }

    @Test func nothingHappensWhileTheAnalysisLags() {
        editor.start(Self.text)
        editor.textView.insertText(" ", replacementRange: NSRange(location: 0, length: 0))
        caret(on: "w)")
        editor.coordinator.inline()
        #expect(editor.textView.string == " " + Self.text)
    }

    @Test func theContextMenuOffersInlineOnAVariable() throws {
        editor.start(Self.text)
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                    windowNumber: editor.window.windowNumber, context: nil, eventNumber: 0,
                                                    clickCount: 1, pressure: 1))
        let text = editor.textView.string as NSString
        let onVariable = try #require(editor.coordinator.textView(editor.textView, menu: NSMenu(), for: event,
                                                                  at: text.range(of: "w)").location))
        #expect(onVariable.items.map(\.title).prefix(2) == [RefactorCommands.renameTitle, RefactorCommands.inlineTitle])
        let onModule = try #require(editor.coordinator.textView(editor.textView, menu: NSMenu(), for: event,
                                                                at: text.range(of: "cube").location + 1))
        #expect(!onModule.items.contains { $0.title == RefactorCommands.inlineTitle })
    }

    @Test func theCommandReachesTheEditor() {
        editor.start(Self.text)
        caret(on: "w =")
        editor.textView.inlineVariable(nil)
        #expect(editor.textView.string == Self.inlined)
    }
}
