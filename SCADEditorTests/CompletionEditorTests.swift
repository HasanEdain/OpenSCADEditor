import AppKit
import Testing
@testable import SCADEditor

/// The completion list in the editor: opened by a pause after two
/// characters or by ⌥Esc, worked by the keys, and accepted as one undo step.
@MainActor
@Suite("Completion list — in the editor", .serialized, .timeLimit(.minutes(1)))
final class CompletionEditorTests {

    private let editor = CompletionHarness()
    private var textView: SourceNSTextView { editor.textView }
    private var coordinator: SourceTextCoordinator { editor.coordinator }
    private var undo: UndoManager? { coordinator.undoManager }

    private func start(_ text: String) { editor.start(text) }
    private func catchUp() { editor.catchUp() }
    private func type(_ text: String) { editor.type(text) }
    private func pause() async throws { try await editor.pause() }
    private func press(_ selector: Selector) { editor.press(selector) }
    private var offered: [String] { editor.offered }

    @Test func twoCharactersAndAPauseOpenTheList() async throws {
        start("module cup() {}\n")
        type("cu")
        #expect(coordinator.completion == nil)                                     // not before the pause
        #expect(try await editor.waitForList())
        #expect(offered.first == "cup")                                            // yours first
        #expect(offered.contains("cube"))
        #expect(coordinator.completionPanel.isVisible)
    }

    @Test func oneCharacterWaitsButOptionEscapeOpensAtOnce() async throws {
        start("")
        type("c")
        try await pause()
        #expect(coordinator.completion == nil)
        textView.complete(nil)
        #expect(offered.contains("cube") && offered.contains("cylinder"))
        coordinator.closeCompletion()
        textView.insertText(";\n", replacementRange: textView.selectedRange())
        catchUp()
        textView.complete(nil)
        #expect(offered.count == BuiltinNames.modules.count)                      // nothing typed: every module
    }

    /// Edit › Complete is a menu item showing ⌥Esc, so App Shortcuts can
    /// rebind it, and opens the list as ⌥Esc does.
    @Test func editCompleteIsAMenuItemThatOpensTheList() throws {
        let edit = NSApp.mainMenu?.items.first { $0.title == "Edit" }?.submenu
        let item = try #require(edit?.items.first { $0.title == CompletionCommands.title })
        #expect(item.keyEquivalent == "\u{1b}")
        #expect(item.keyEquivalentModifierMask == .option)
        start("module cup() {}\n")
        type("c")
        #expect(CompletionCommands.complete(to: textView))
        #expect(offered.first == "cup")
    }

    /// Each user action its own undo group, as each key event is in the app.
    private func asOneAction(_ undo: UndoManager, _ action: () -> Void) {
        undo.beginUndoGrouping()
        action()
        undo.endUndoGrouping()
    }

    @Test func returnAcceptsAsOneUndoStepAndTheListStaysClosed() async throws {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        coordinator.undoManager = grouped
        start("")
        asOneAction(grouped) { type("cu") }
        #expect(try await editor.waitForList())
        asOneAction(grouped) { press(#selector(NSResponder.insertNewline(_:))) }
        #expect(textView.string == "cube([x, y, z])")
        #expect(coordinator.document.text == "cube([x, y, z])")
        #expect(coordinator.completion == nil)
        catchUp()
        try await pause()
        #expect(coordinator.completion == nil)                                     // accepting isn't typing
        grouped.undo()
        #expect(textView.string == "cu")                                           // the completion alone
        grouped.undo()
        #expect(textView.string.isEmpty)
    }

    @Test func theArrowsChooseAndTabAccepts() async throws {
        start("")
        type("cy")
        textView.complete(nil)
        let first = offered.first
        press(#selector(NSResponder.moveDown(_:)))
        press(#selector(NSResponder.moveUp(_:)))
        press(#selector(NSResponder.moveUp(_:)))                                   // stops at the first
        #expect(coordinator.completion?.selectedItem?.name == first)
        press(#selector(NSResponder.insertTab(_:)))
        #expect(textView.string == "cylinder(h, r1, r2)")
    }

    @Test func escapeClosesAndMovingOffTheNameCloses() async throws {
        start("x = 1;\n")
        type("cu")
        textView.complete(nil)
        press(#selector(NSResponder.cancelOperation(_:)))
        #expect(coordinator.completion == nil)
        #expect(textView.string == "x = 1;\ncu")
        textView.complete(nil)
        #expect(coordinator.completion != nil)
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(coordinator.completion == nil)
    }

    @Test func typingNarrowsTheOpenListKeepingTheChoice() async throws {
        start("")
        type("c")
        textView.complete(nil)
        while coordinator.completion?.selectedItem?.name != "cylinder" { press(#selector(NSResponder.moveDown(_:))) }
        type("y")
        #expect(offered == ["cylinder"])
        #expect(coordinator.completion?.selectedItem?.name == "cylinder")
        type("z")
        #expect(coordinator.completion == nil)                                     // nothing left to offer
    }

    @Test func nothingOpensInAComment() async throws {
        start("// ")
        type("cu")
        try await pause()
        textView.complete(nil)
        #expect(coordinator.completion == nil)
    }

    @Test func otherKeysPassToTheTextView() async throws {
        start("")
        type("cu")
        textView.complete(nil)
        #expect(!coordinator.textView(textView, doCommandBy: #selector(NSResponder.moveLeft(_:))))
        coordinator.closeCompletion()
        #expect(!coordinator.textView(textView, doCommandBy: #selector(NSResponder.insertNewline(_:))))
    }
}
