import AppKit
import Testing
@testable import SCADEditor

extension FindPasteboardSuites {

    /// Find reaches folded lines (`find-in-folds`): the match shown, as you
    /// type or by Find Next, opens only the folds holding it; Find All selects
    /// every match and opens none.
    @MainActor
    @Suite("Find in folds — matches on hidden lines", .serialized, .timeLimit(.minutes(1)))
    final class FindInFoldsTests {

        private static let text = """
            module a() {
              cube(1);
            }
            module b() {
              sphere(2);
              cube(3);
            }
            cube(4);

            """

        private let findBefore = NSPasteboard(name: .find).string(forType: .string)

        deinit {
            let find = NSPasteboard(name: .find)
            find.clearContents()
            if let findBefore { find.setString(findBefore, forType: .string) }
        }

        /// The editor folded throughout, its find bar open, with `search` typed
        /// into the bar as the app's user types it: searching as you type, as
        /// the app does.
        private func folded(searching search: String) async throws -> (SourceNSTextView, SourceTextCoordinator) {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                                   backing: .buffered, defer: false)
            KeptAlive.keep(window)
            let (scrollView, textView) = SourceTextView.makeEditor()
            scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
            window.contentView = scrollView
            let coordinator = SourceTextCoordinator(document: SCADDocument(text: Self.text))
            KeptAlive.keep(coordinator)
            coordinator.attach(textView)
            coordinator.update(revision: 0, style: .standard)
            coordinator.show(LiveTokens(SourceText(Self.text)).named(by: DocumentAnalysis(Self.text)), generation: 1)
            coordinator.perform(.foldAll)
            try #require(coordinator.foldState.folds.count == 2)
            textView.setSelectedRange(NSRange(location: 0, length: 0))
            perform(.showFindInterface, in: textView)
            let field = try #require(searchField(in: scrollView))
            window.makeFirstResponder(field)
            let editor = try #require(window.fieldEditor(false, for: field) as? NSTextView)
            for character in search {
                editor.insertText(String(character), replacementRange: NSRange(location: NSNotFound, length: 0))
                try await settle()
            }
            return (textView, coordinator)
        }

        private func searchField(in view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable { return field }
            return view.subviews.lazy.compactMap { self.searchField(in: $0) }.first
        }

        private func perform(_ action: NSTextFinder.Action, in textView: NSTextView) {
            let item = NSMenuItem()
            item.tag = action.rawValue
            textView.performTextFinderAction(item)
        }

        /// Searching as you type runs in the background and reports on the
        /// main queue, which a nested run loop inside a main-actor test never
        /// drains (`Spikes/FindInFolds.md`): yield it, as long as the finder takes.
        private func settle() async throws {
            try await Task.sleep(for: Self.searchWait)
        }

        private static let searchWait: Duration = .milliseconds(300)

        private func location(of match: String, after: Int = 0) -> Int {
            let text = Self.text as NSString
            return text.range(of: match, range: NSRange(location: after, length: text.length - after)).location
        }

        @Test func typingOpensOnlyTheFoldHoldingTheFirstMatch() async throws {
            let (_, coordinator) = try await folded(searching: "sphere")
            #expect(coordinator.foldState.folds.count == 1)                     // b's opened, a's still folded
            #expect(coordinator.foldState.hides(lineStartingAt: location(of: "  cube(1)")))
        }

        @Test func findNextStepsThroughMatchesInDifferentFolds() async throws {
            let (textView, coordinator) = try await folded(searching: "cube")
            #expect(coordinator.foldState.folds.count == 1)                     // cube(1), in a
            #expect(coordinator.foldState.hides(lineStartingAt: location(of: "  sphere")))
            perform(.nextMatch, in: textView)
            let clock = ContinuousClock(), start = clock.now
            while !coordinator.foldState.isEmpty, clock.now - start < .seconds(5) { try await Task.sleep(for: .milliseconds(20)) }
            #expect(coordinator.foldState.isEmpty,                              // cube(3), in b
                    "after \(clock.now - start): selection \(textView.selectedRange()), folds \(coordinator.foldState.folds.map(\.hidden)), cube(3) at \(location(of: "cube(3)"))")
        }

        @Test func findAllSelectsEveryMatchAndOpensNoFold() async throws {
            let (textView, coordinator) = try await folded(searching: "cube")
            coordinator.perform(.foldAll)
            perform(.selectAll, in: textView)
            try await settle()
            #expect(textView.selectedRanges.count == 3)
            #expect(coordinator.foldState.folds.count == 2)
        }

        @Test func theBackgroundSearchReadsTheWholeCurrentText() async throws {
            let (textView, coordinator) = try await folded(searching: "cube")
            let client = textView.findClient
            let read = await Task.detached { client.string }.value
            #expect(read == Self.text)
            textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
            #expect(textView.string == "x" + Self.text)
            let edited = await Task.detached { client.string }.value
            #expect(edited == "x" + Self.text)
            // The coordinator keeps the copy current; it must outlive the edit.
            withExtendedLifetime(coordinator) {}
        }

        /// The find indicator and the search-as-you-type overlay sit where the
        /// match is drawn: rectangles in the text view, from the layout.
        @Test func aMatchIsReportedWhereItIsDrawn() async throws {
            let (textView, coordinator) = try await folded(searching: "cube")
            coordinator.perform(.unfoldAll)
            let match = NSRange(location: location(of: "cube(3)"), length: 4)
            let rects = try #require(textView.findClient.rects(forCharacterRange: match)).map(\.rectValue)
            #expect(rects.count == 1)
            let rect = try #require(rects.first)
            let lineHeight = EditorStyle.standard.font.ascender - EditorStyle.standard.font.descender
            #expect(rect.height > 0 && rect.height < 2 * lineHeight)
            #expect(textView.bounds.contains(rect))
            let caret = textView.firstRect(forCharacterRange: match, actualRange: nil)
            let onScreen = textView.window?.convertToScreen(textView.convert(rect, to: nil)) ?? .zero
            #expect(abs(onScreen.midY - caret.midY) < 1)
        }

        @Test func replaceAllReachesFoldedTextInOneUndoStep() async throws {
            let (textView, coordinator) = try await folded(searching: "cube")
            let undo = UndoManager()
            coordinator.undoManager = undo
            perform(.replaceAll, in: textView)
            #expect(!textView.string.contains("cube"))
            #expect(coordinator.document.text == textView.string)
            undo.undo()
            #expect(textView.string == Self.text)
        }
    }
}
