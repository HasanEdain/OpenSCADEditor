import AppKit

/// The completion list (`CompletionCandidates`, `CompletionPanel`): typing
/// two characters of a name and pausing opens it, as does ⌥Esc (the text
/// view's `complete:`) anywhere a name can go. While open it narrows as the
/// tokens catch up with typing, and keeps the keyboard in the text view: ↑
/// and ↓ choose, Return or Tab accepts, Esc closes, and moving the caret off
/// the name closes it. Accepting replaces the name typed with the one chosen,
/// and a module's or function's call with its placeholders
/// (`CompletionInsertion`), as one undo step of its own.
extension SourceTextCoordinator {

    /// The pause after typing before the list opens.
    static let completionDelay: Duration = .milliseconds(300)
    /// How much of a name opens the list by itself.
    static let completionMinimumWord = 2

    /// The latest analysis, for the names in scope and the file's definitions, once per update.
    func show(_ analysis: DocumentAnalysis?, generation: Int) {
        guard generation != shownAnalysisGeneration else { return }
        shownAnalysisGeneration = generation
        self.analysis = analysis
        refreshCompletion()
        symbolsAnalysed()
    }

    /// After an edit: typing (not deleting) waits for a pause to open the list.
    func completionTextEdited(inserted: Bool) {
        completionWait?.cancel()
        guard inserted, completion == nil, !isAcceptingCompletion, textView?.isEditable == true else { return }
        completionWait = Task { [weak self] in
            try? await Task.sleep(for: Self.completionDelay)
            guard !Task.isCancelled else { return }
            self?.completionRequest = .automatic
            self?.openCompletionIfReady()
        }
    }

    /// ⌥Esc or F5: open it now, however little is typed.
    func requestCompletion() {
        completionRequest = .explicit
        openCompletionIfReady()
    }

    /// The tokens caught up with the text: open a list waiting for them, or narrow the open one.
    func completionTokensChanged() {
        if completionRequest != nil { openCompletionIfReady() } else { refreshCompletion() }
    }

    /// The caret moved: off the name, the list closes.
    func completionCaretMoved() {
        guard completion != nil, tokensMatchEditCount == editCount else { return }
        refreshCompletion()
    }

    func openCompletionIfReady() {
        guard let request = completionRequest, tokensMatchEditCount == editCount else { return }
        completionRequest = nil
        guard let context = caretContext(), context.place != .none,
              request == .explicit || context.word.count >= Self.completionMinimumWord else { return }
        present(context, keeping: nil)
    }

    func refreshCompletion() {
        guard let session = completion, tokensMatchEditCount == editCount else { return }
        guard let context = caretContext(), context.place != .none, context.wordRange.location == session.wordStart else {
            closeCompletion()
            return
        }
        present(context, keeping: session.selectedItem)
    }

    func closeCompletion() {
        completionWait?.cancel()
        completionRequest = nil
        guard completion != nil else { return }
        completion = nil
        completionPanel.hide()
    }

    /// Replaces the name typed with `item` (the chosen one if `nil`), as one undo step.
    func acceptCompletion(_ item: CompletionItem? = nil) {
        guard let textView, let session = completion, let item = item ?? session.selectedItem else { return }
        let caret = textView.selectedRange().location
        closeCompletion()
        let range = NSRange(location: session.wordStart, length: max(0, caret - session.wordStart))
        let text = textView.string as NSString
        let callFollows = caret < text.length && text.character(at: caret) == Self.openParen
        let insertion = CompletionInsertion.make(for: item, resolution: analysis?.resolution, callFollows: callFollows)
        // A replacement through the text view, not typing: undo takes it back
        // alone, never with the letters typed before it.
        textView.breakUndoCoalescing()
        guard textView.shouldChangeText(in: range, replacementString: insertion.text) else { return }
        isAcceptingCompletion = true
        textView.textStorage?.replaceCharacters(in: range, with: insertion.text)
        textView.didChangeText()
        isAcceptingCompletion = false
        placeCall(insertion, at: range.location)
    }

    private static let openParen = UInt16(UInt8(ascii: "("))

    /// Keys while the list is open, then Tab between placeholders, then Tab
    /// as spaces (`softTabCommand`); the rest go to the text view.
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard completion != nil else { return placeholderCommand(selector) || softTabCommand(selector) }
        switch selector {
        case #selector(NSResponder.moveUp(_:)): moveCompletion(by: -1)
        case #selector(NSResponder.moveDown(_:)): moveCompletion(by: 1)
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)): acceptCompletion()
        case #selector(NSResponder.cancelOperation(_:)): closeCompletion()
        default: return false
        }
        return true
    }

    private func moveCompletion(by step: Int) {
        guard var session = completion, let textView, let window = textView.window else { return }
        session.move(by: step)
        completion = session
        completionPanel.show(session, at: completionOrigin(session.wordStart, in: textView), over: window) { [weak self] in
            self?.acceptCompletion($0)
        }
    }

    /// Where the caret is, for completion, from tokens of the text shown; `nil` with a selection.
    private func caretContext() -> CompletionContext? {
        guard let textView, let tokens = liveTokens, textView.selectedRange().length == 0 else { return nil }
        return CompletionContext.at(textView.selectedRange().location, in: tokens)
    }

    private func present(_ context: CompletionContext, keeping kept: CompletionItem?) {
        guard let textView, let window = textView.window, let tokens = liveTokens else { return }
        let items = CompletionCandidates.items(for: context, analysis: analysis, current: tokens.source)
        guard let session = CompletionSession(items: items, wordStart: context.wordRange.location, keeping: kept) else {
            closeCompletion()
            return
        }
        completion = session
        completionPanel.show(session, at: completionOrigin(session.wordStart, in: textView), over: window) { [weak self] in
            self?.acceptCompletion($0)
        }
    }

    /// Below the start of the name, on screen.
    private func completionOrigin(_ location: Int, in textView: NSTextView) -> NSPoint {
        let rect = textView.firstRect(forCharacterRange: NSRange(location: location, length: 0), actualRange: nil)
        return NSPoint(x: rect.minX, y: rect.minY)
    }
}
