import AppKit
import Testing
@testable import SCADEditor

/// Find reaches folded lines (`find-in-folds`): Find Next opens only the
/// folds holding the match it lands on; Find All selects every match and
/// opens none.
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

    private func folded(searching search: String) throws -> (SourceNSTextView, SourceTextCoordinator) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                              backing: .buffered, defer: false)
        KeptAlive.keep(window)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: Self.text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        coordinator.show(LiveTokens(SourceText(Self.text)).named(by: DocumentAnalysis(Self.text)), generation: 1)
        coordinator.perform(.foldAll)
        try #require(coordinator.foldState.folds.count == 2)
        let find = NSPasteboard(name: .find)
        find.clearContents()
        find.setString(search, forType: .string)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.finder.isIncrementalSearchingEnabled = Self.incremental
        perform(.showFindInterface, in: textView)
        return (textView, coordinator)
    }

    private func perform(_ action: NSTextFinder.Action, in textView: NSTextView) {
        let item = NSMenuItem()
        item.tag = action.rawValue
        textView.performTextFinderAction(item)
    }

    /// Incremental search finds in the background and selects a turn of
    /// the run loop later: Find Next, then wait for the selection to move.
    private func findNext(in textView: NSTextView) {
        let before = textView.selectedRange()
        perform(.nextMatch, in: textView)
        let deadline = Date().addingTimeInterval(Self.searchWait)
        while textView.selectedRange() == before, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(Self.searchStep))
        }
    }

    private static let searchWait: TimeInterval = 2
    /// Incremental Find Next searches what the bar holds and doesn't move
    /// without a key window (nor did the text view's own, in tests); these
    /// run the same finder searching on demand, and the app's incremental
    /// one is checked by hand.
    private static let incremental = false
    private static let searchStep: TimeInterval = 0.01

    private func location(of match: String, after: Int = 0) -> Int {
        let text = Self.text as NSString
        return text.range(of: match, range: NSRange(location: after, length: text.length - after)).location
    }

    @Test func findNextOpensOnlyTheFoldHoldingTheMatch() throws {
        let (textView, coordinator) = try folded(searching: "sphere")
        findNext(in: textView)
        #expect(textView.selectedRange() == NSRange(location: location(of: "sphere"), length: 6))
        #expect(coordinator.foldState.folds.count == 1)                     // b's opened, a's still folded
        #expect(coordinator.foldState.hides(lineStartingAt: location(of: "  cube(1)")))
    }

    @Test func findNextStepsThroughMatchesInDifferentFolds() throws {
        let (textView, coordinator) = try folded(searching: "cube")
        findNext(in: textView)
        #expect(textView.selectedRange().location == location(of: "cube(1)"))
        #expect(coordinator.foldState.folds.count == 1)
        findNext(in: textView)
        #expect(textView.selectedRange().location == location(of: "cube(3)"))
        #expect(coordinator.foldState.isEmpty)
    }

    @Test func findAllSelectsEveryMatchAndOpensNoFold() throws {
        let (textView, coordinator) = try folded(searching: "cube")
        perform(.selectAll, in: textView)
        #expect(textView.selectedRanges.count == 3)
        #expect(coordinator.foldState.folds.count == 2)
    }

    /// Searching as you type reads the text in the background: the client
    /// hands it a copy, whole and current, without touching the text view.
    @Test func theBackgroundSearchReadsTheWholeCurrentText() async throws {
        let (textView, coordinator) = try folded(searching: "cube")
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
    @Test func aMatchIsReportedWhereItIsDrawn() throws {
        let (textView, coordinator) = try folded(searching: "cube")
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

    @Test func replaceAllReachesFoldedTextInOneUndoStep() throws {
        let (textView, coordinator) = try folded(searching: "cube")
        let undo = UndoManager()
        coordinator.undoManager = undo
        perform(.replaceAll, in: textView)
        #expect(!textView.string.contains("cube"))
        #expect(coordinator.document.text == textView.string)
        undo.undo()
        #expect(textView.string == Self.text)
    }
}
