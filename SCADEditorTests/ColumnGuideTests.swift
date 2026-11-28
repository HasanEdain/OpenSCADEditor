import AppKit
import Testing
@testable import SCADEditor

/// The column guide sits at its column, follows the preference and the
/// view's size live, lets clicks through, and the text wraps at the view's
/// edge, never at the guide; the letters past it are dimmed, the background
/// left alone.
@MainActor
@Suite("Column guide — at its column, live, display only")
struct ColumnGuideTests {

    private static let viewWidth: CGFloat = 2_000
    private static let viewHeight: CGFloat = 600

    private func editor(_ text: String = "cube(1);") -> (NSTextView, SourceTextCoordinator) {
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: Self.viewWidth, height: Self.viewHeight))
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        return (textView, coordinator)
    }

    private func expectedX(_ column: Int, in textView: NSTextView) -> CGFloat {
        let digit = ("0" as NSString).size(withAttributes: [.font: EditorStyle.standard.font]).width
        return textView.textContainerOrigin.x + (textView.textContainer?.lineFragmentPadding ?? 0) + CGFloat(column) * digit
    }

    @Test func theGuideSitsAtItsColumnAndCoversTheRest() {
        let (textView, coordinator) = editor()
        let x = expectedX(ColumnGuide.defaultColumn, in: textView)
        #expect(coordinator.guideView.frame.minX == x)
        #expect(coordinator.guideView.frame.maxX == textView.bounds.maxX)
        #expect(coordinator.guideView.frame.height == textView.bounds.height)
    }

    @Test func changingTheColumnMovesItLive() {
        let (textView, coordinator) = editor()
        coordinator.update(revision: 0, style: .standard, guideColumn: 120)
        #expect(coordinator.guideView.frame.minX == expectedX(120, in: textView))
    }

    @Test func resizingTheViewResizesTheGuide() {
        let (textView, coordinator) = editor()
        textView.setFrameSize(NSSize(width: Self.viewWidth / 2, height: Self.viewHeight * 2))
        #expect(coordinator.guideView.frame.maxX == textView.bounds.maxX)
        #expect(coordinator.guideView.frame.height == textView.bounds.height)
    }

    /// TextKit 2 adds the views it draws text in as it lays text out; the
    /// guide's line stays above them, or the text would cover it.
    @Test func theGuideStaysAboveTheTextAfterLayout() throws {
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.frame = NSRect(x: 0, y: 0, width: Self.viewWidth, height: Self.viewHeight)
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: String(repeating: "x = 1; ", count: 30)))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let layout = try #require(textView.textLayoutManager)
        layout.ensureLayout(for: layout.documentRange)
        textView.layoutSubtreeIfNeeded()
        textView.addSubview(NSView())
        #expect(textView.subviews.last === coordinator.guideView)
    }

    @Test func clicksPassThroughToTheText() {
        let (_, coordinator) = editor()
        #expect(coordinator.guideView.hitTest(NSPoint(x: 1, y: 1)) == nil)
    }

    @Test func textWrapsAtTheViewsEdgeAndIsNeverChanged() {
        let long = String(repeating: "x = 1; ", count: 40)
        let (textView, coordinator) = editor(long)
        coordinator.update(revision: 1, style: .standard, guideColumn: 20)
        #expect(textView.textContainer?.widthTracksTextView == true)
        #expect(textView.string == long)
    }

    // MARK: Past the guide

    @Test(arguments: [
        ("short;", 10, [NSRange]()),                                            // never reaches it
        ("0123456789", 10, []),                                                 // exactly the column
        ("0123456789ab", 10, [NSRange(location: 10, length: 2)]),
        ("0123456789ab\nxy", 10, [NSRange(location: 10, length: 2)]),           // the break isn't dimmed
        ("0123456789ab\n0123456789cd", 10, [NSRange(location: 10, length: 2), NSRange(location: 23, length: 2)]),
        ("abc", 0, [NSRange(location: 0, length: 3)]),
        ("", 10, []),
    ])
    func thePastTheGuideCharactersAreEachLinesFromItsColumn(_ text: String, _ column: Int, _ expected: [NSRange]) {
        let ns = text as NSString
        #expect(ColumnGuide.pastGuide(in: ns, lines: NSRange(location: 0, length: ns.length), column: column) == expected)
    }

    @Test func onlyTheLinesAskedForCount() {
        let ns = "0123456789ab\n0123456789cd" as NSString
        #expect(ColumnGuide.pastGuide(in: ns, lines: NSRange(location: 13, length: 12), column: 10)
                == [NSRange(location: 23, length: 2)])
    }

    @Test func lettersPastTheGuideAreDimmedInTheirOwnColor() throws {
        let text = "x = 1; // \(String(repeating: "c", count: 30))\n"
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.frame = NSRect(x: 0, y: 0, width: Self.viewWidth, height: Self.viewHeight)
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard, guideColumn: 20, guideDim: 0.5)
        coordinator.show(LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text)), generation: 1)
        let storage = try #require(textView.textStorage)
        let before = storage.attribute(.foregroundColor, at: 15, effectiveRange: nil) as? NSColor
        let past = storage.attribute(.foregroundColor, at: 25, effectiveRange: nil) as? NSColor
        #expect(before == SyntaxTheme.standard.color(for: .comment))
        #expect(past == SyntaxTheme.standard.color(for: .comment).withAlphaComponent(0.5))   // the comment's color, dimmed
        #expect(storage.attribute(.backgroundColor, at: 25, effectiveRange: nil) == nil)
        // Full strength turns it off, at once.
        coordinator.update(revision: 0, style: .standard, guideColumn: 20, guideDim: 1)
        #expect(storage.attribute(.foregroundColor, at: 25, effectiveRange: nil) as? NSColor == SyntaxTheme.standard.color(for: .comment))
        // A new column moves it.
        coordinator.update(revision: 0, style: .standard, guideColumn: 30, guideDim: 0.5)
        #expect(storage.attribute(.foregroundColor, at: 25, effectiveRange: nil) as? NSColor == SyntaxTheme.standard.color(for: .comment))
        #expect(storage.attribute(.foregroundColor, at: 35, effectiveRange: nil) as? NSColor
                == SyntaxTheme.standard.color(for: .comment).withAlphaComponent(0.5))
    }

    @Test func theGuideNoLongerWashesTheBackground() {
        let (_, coordinator) = editor()
        coordinator.guideView.updateLayer()
        #expect(coordinator.guideView.layer?.backgroundColor == nil)
    }
}
