import AppKit
import Testing
@testable import SCADEditor

/// The column guide sits at its column, follows the preference and the
/// view's size live, lets clicks through, and the text wraps at the view's
/// edge, never at the guide.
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

    @Test func resizingTheViewResizesTheWash() {
        let (textView, coordinator) = editor()
        textView.setFrameSize(NSSize(width: Self.viewWidth / 2, height: Self.viewHeight * 2))
        #expect(coordinator.guideView.frame.maxX == textView.bounds.maxX)
        #expect(coordinator.guideView.frame.height == textView.bounds.height)
    }

    /// TextKit 2 adds the views it draws text in as it lays text out; the
    /// wash stays above them, or text past the guide wouldn't be dimmed.
    @Test func theWashStaysAboveTheTextAfterLayout() throws {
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
}
