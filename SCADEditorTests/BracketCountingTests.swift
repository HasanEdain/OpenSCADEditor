import AppKit
import Testing
@testable import SCADEditor

/// While typing, before the analysis lands, brackets pair by counting the
/// live tokens: strings and comments don't count, and a stray closer pairs
/// with nothing.
@MainActor
@Suite("Bracket counting — pairs while typing")
struct BracketCountingTests {

    /// Each pair as the text of its two brackets' offsets.
    private func pairs(_ text: String) -> [String] {
        let source = SourceText(text)
        let counted = BracketPairs(counting: LiveTokens(source).tokens)
        return counted.pairs.map { "\($0.open.start.utf8)-\($0.close.start.utf8)" }
    }

    @Test func nestedBracketsPairInnermostFirst() {
        #expect(pairs("f([1, {2}]);") == ["6-8", "2-9", "1-10"])
    }

    @Test func bracketsInStringsAndCommentsDontCount() {
        #expect(pairs("f(\")\") // )\n") == ["1-5"])
        #expect(pairs("f(/* ) */)") == ["1-9"])
    }

    @Test func aMismatchedOrStrayCloserPairsWithNothing() {
        #expect(pairs("f(]") == [])
        #expect(pairs(") (x)") == ["2-4"])
        #expect(pairs("(((") == [])
    }

    @Test func emptyTextHasNoPairs() {
        #expect(pairs("") == [])
    }

    /// Tokens with no analysis behind them still highlight the pair at the caret.
    @Test func theCaretsPairIsHighlightedBeforeTheAnalysisLands() throws {
        let text = "cube([1, 2]);\n"
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        try #require(textView.textLayoutManager).textViewportLayoutController.layoutViewport()
        let unanalysed = LiveTokens(SourceText(text))
        #expect(unanalysed.pairs == nil)
        coordinator.show(unanalysed, generation: 1)
        textView.setSelectedRange(NSRange(location: 5, length: 0))          // before "["
        let background = { (at: Int) in textView.textStorage?.attribute(.backgroundColor, at: at, effectiveRange: nil) as? NSColor }
        #expect(background(5) == SyntaxTheme.standard.bracketPairBackground)
        #expect(background(10) == SyntaxTheme.standard.bracketPairBackground)
        #expect(background(4) == nil)
    }
}
