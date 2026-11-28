import AppKit
import Testing
@testable import SCADEditor

/// The gutter: always beside the text, as wide as the font needs, and it
/// finds the lines in view, top to bottom, for what it holds to draw.
@MainActor
@Suite("Gutter — beside the text, the lines in view", .timeLimit(.minutes(1)))
struct EditorGutterTests {

    private static let size = NSSize(width: 600, height: 300)

    private func editor(_ text: String, style: EditorStyle = .standard)
        throws -> (NSScrollView, NSTextView, SourceTextCoordinator, EditorGutter, NSWindow) {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled],
                              backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(origin: .zero, size: Self.size)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: style)
        try #require(textView.textLayoutManager).textViewportLayoutController.layoutViewport()
        let gutter = try #require(scrollView.verticalRulerView as? EditorGutter)
        return (scrollView, textView, coordinator, gutter, window)
    }

    private func lines(_ count: Int) -> String {
        (1 ... count).map { "line\($0) = \($0);" }.joined(separator: "\n")
    }

    @Test func theEditorHasAGutterBesideTheTextAndStaysTextKit2() throws {
        let (scrollView, textView, coordinator, gutter, _) = try editor("cube(1);\n")
        #expect(scrollView.rulersVisible && scrollView.hasVerticalRuler)
        #expect(gutter.clientView === textView)
        #expect(coordinator.gutter === gutter)
        #expect(textView.textLayoutManager != nil)
        #expect(textView.visibleRect.minX == -gutter.ruleThickness)          // the text starts after it
    }

    @Test func itIsShownWithNothingToHold() throws {
        let (scrollView, _, _, gutter, _) = try editor("")
        #expect(scrollView.rulersVisible)
        #expect(gutter.ruleThickness > 0)
    }

    @Test func itsWidthFollowsTheFont() throws {
        let large = EditorStyle(family: nil, size: 28, weight: .regular, isItalic: false, textColor: .textColor,
                                backgroundColor: .textBackgroundColor, insertionPointColor: .textColor)
        let (_, _, coordinator, gutter, _) = try editor("cube(1);\n")
        let standard = gutter.ruleThickness
        #expect(standard == gutter.numbersWidth + EditorGutter.controlWidth(for: EditorStyle.standard.font))
        coordinator.update(revision: 0, style: large)
        #expect(gutter.ruleThickness == gutter.numbersWidth + EditorGutter.controlWidth(for: large.font))
        #expect(gutter.ruleThickness > standard)
    }

    @Test func theRowsInViewRunTopToBottomFromTheFirstLine() throws {
        let (_, _, _, gutter, _) = try editor(lines(100))
        let rows = gutter.rowsInView()
        #expect(rows.first?.location == 0)
        #expect(rows.count > 5 && rows.count < 100)                            // only what is in view
        #expect(zip(rows, rows.dropFirst()).allSatisfy { $0.location < $1.location && $0.frame.maxY <= $1.frame.minY + 0.5 })
        #expect(rows.allSatisfy { $0.frame.width == gutter.ruleThickness && $0.lineHeight > 0 })
    }

    @Test func afterAScrollTheRowsAreTheLinesNowInView() throws {
        let (_, textView, _, gutter, _) = try editor(lines(200))
        let text = textView.string as NSString
        let line120 = text.range(of: "line120 =").location
        textView.scrollRangeToVisible(NSRange(location: line120, length: 0))
        textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
        let rows = gutter.rowsInView()
        let row = try #require(rows.first { $0.location == line120 })
        // The row sits where its line is drawn: the same height, inside the gutter's bounds.
        let lineRect = textView.firstRect(forCharacterRange: NSRange(location: line120, length: 1), actualRange: nil)
        let rowOnScreen = gutter.window?.convertToScreen(gutter.convert(row.frame, to: nil)) ?? .zero
        #expect(abs(rowOnScreen.midY - lineRect.midY) < row.frame.height / 2)
        #expect((rows.first?.location ?? 0) > 0)
    }

    @Test func aWrappedLineIsOneRowWithItsFirstLinesHeight() throws {
        let long = String(repeating: "word ", count: 200)
        let (_, _, _, gutter, _) = try editor("a = 1;\n" + long + "\nb = 2;\n")
        let rows = gutter.rowsInView()
        #expect(rows.count >= 3)
        let wrapped = rows[1]
        #expect(wrapped.frame.height > 2 * wrapped.lineHeight)
        #expect(abs(rows[0].frame.height - rows[0].lineHeight) < 1)
    }

    @Test func drawingHandsEachRowInViewToWhatItHolds() throws {
        let (_, _, _, gutter, _) = try editor(lines(50))
        var drawn: [Int] = []
        gutter.drawRow = { drawn.append($0.location) }
        let bitmap = try #require(gutter.bitmapImageRepForCachingDisplay(in: gutter.bounds))
        gutter.cacheDisplay(in: gutter.bounds, to: bitmap)
        // AppKit may draw a ruler more than once a display; each pass draws every row in view.
        let rows = gutter.rowsInView().map(\.location)
        #expect(!drawn.isEmpty && drawn.count.isMultiple(of: rows.count))
        #expect(Array(drawn.prefix(rows.count)) == rows)
        #expect(Set(drawn) == Set(rows))
    }
}
