import AppKit
@testable import SCADEditor

/// An editor in a window for completion tests, typed into as a user types:
/// the tokens catch up after each character, as the app's tokenizer does.
@MainActor
final class CompletionHarness {

    let textView: SourceNSTextView
    let coordinator: SourceTextCoordinator
    let window: NSWindow
    private var generation = 1
    private var analysisGeneration = 0

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                          backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        coordinator = SourceTextCoordinator(document: SCADDocument(text: ""))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        coordinator.undoManager = UndoManager()
        self.textView = textView
        KeptAlive.keep(window)
        KeptAlive.keep(coordinator)
    }

    /// Starts with `text`, analysed, the caret at its end.
    func start(_ text: String) {
        if !text.isEmpty { textView.insertText(text, replacementRange: NSRange(location: 0, length: 0)) }
        analysisGeneration += 1
        coordinator.show(DocumentAnalysis(text), generation: analysisGeneration)
        catchUp()
        coordinator.closeCompletion()
    }

    /// The tokens catching up with the text.
    func catchUp() {
        generation += 1
        coordinator.show(LiveTokens(SourceText(coordinator.document.text)), generation: generation)
    }

    func type(_ text: String) {
        for character in text {
            textView.insertText(String(character), replacementRange: textView.selectedRange())
            catchUp()
        }
    }

    func press(_ selector: Selector) {
        textView.doCommand(by: selector)
    }

    func pause() async throws {
        try await Task.sleep(for: SourceTextCoordinator.completionDelay * 2)
    }

    /// Waits for the list to open after a pause, however busy the machine; `false` if it never does.
    func waitForList() async throws -> Bool {
        let deadline = ContinuousClock.now + Self.listWait
        while coordinator.completion == nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: Self.listPoll)
        }
        // Other tests may have held the main actor past the deadline: the
        // pause's own wait gets one more turn before the answer.
        if coordinator.completion == nil { try await pause() }
        return coordinator.completion != nil
    }

    private static let listWait: Duration = .seconds(10)
    private static let listPoll: Duration = .milliseconds(20)

    /// Types `word`, opens the list with ⌥Esc, chooses `name` and accepts it with Return.
    func complete(_ word: String, choosing name: String) {
        type(word)
        textView.complete(nil)
        while let chosen = coordinator.completion?.selectedItem?.name, chosen != name,
              coordinator.completion?.items.last?.name != chosen {
            press(#selector(NSResponder.moveDown(_:)))
        }
        press(#selector(NSResponder.insertNewline(_:)))
    }

    var offered: [String] { coordinator.completion?.items.map(\.name) ?? [] }

    var selectedText: String {
        (textView.string as NSString).substring(with: textView.selectedRange())
    }

    func close() {
        coordinator.closeCompletion()
    }
}
