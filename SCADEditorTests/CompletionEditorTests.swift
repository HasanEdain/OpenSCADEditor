import AppKit
import Testing
@testable import SCADEditor

/// The completion list in the editor: opened by a pause after two
/// characters or by ⌥Esc, worked by the keys, and accepted as one undo step.
@MainActor
@Suite("Completion list — in the editor", .serialized, .timeLimit(.minutes(1)))
final class CompletionEditorTests {

    private let textView: SourceNSTextView
    private let coordinator: SourceTextCoordinator
    private let window: NSWindow
    private let undo = UndoManager()
    private var generation = 1

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                          backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        coordinator = SourceTextCoordinator(document: SCADDocument(text: ""))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        coordinator.undoManager = undo
        self.textView = textView
        KeptAlive.keep(window)
        KeptAlive.keep(coordinator)
    }

    deinit {
        MainActor.assumeIsolated { coordinator.closeCompletion() }
    }

    /// Starts with `text`, analysed, the caret at its end.
    private func start(_ text: String) {
        if !text.isEmpty { textView.insertText(text, replacementRange: NSRange(location: 0, length: 0)) }
        coordinator.show(DocumentAnalysis(text))
        catchUp()
        coordinator.closeCompletion()
    }

    /// The tokens catching up with the text, as the app's tokenizer does.
    private func catchUp() {
        generation += 1
        coordinator.show(LiveTokens(SourceText(coordinator.document.text)), generation: generation)
    }

    private func type(_ text: String) {
        for character in text {
            textView.insertText(String(character), replacementRange: textView.selectedRange())
            catchUp()
        }
    }

    private func pause() async throws {
        try await Task.sleep(for: SourceTextCoordinator.completionDelay * 2)
    }

    private func press(_ selector: Selector) {
        textView.doCommand(by: selector)
    }

    private var offered: [String] { coordinator.completion?.items.map(\.name) ?? [] }

    @Test func twoCharactersAndAPauseOpenTheList() async throws {
        start("module cup() {}\n")
        type("cu")
        #expect(coordinator.completion == nil)                                     // not before the pause
        try await pause()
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
        try await pause()
        asOneAction(grouped) { press(#selector(NSResponder.insertNewline(_:))) }
        #expect(textView.string == "cube")
        #expect(coordinator.document.text == "cube")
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
        #expect(textView.string == "cylinder")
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
