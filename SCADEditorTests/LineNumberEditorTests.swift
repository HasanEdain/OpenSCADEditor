import AppKit
import Testing
@testable import SCADEditor

/// Line numbers in the editor's gutter: each line in view numbered on its
/// first row, the caret's apart, skipping folded lines; the column follows
/// the last line number and the setting, and a click or drag on it selects lines.
@MainActor
@Suite("Line numbers — in the editor's gutter", .timeLimit(.minutes(1)))
struct LineNumberEditorTests {

    private func editor(_ text: String, numbered: Bool = true)
        throws -> (NSTextView, SourceTextCoordinator, EditorGutter, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 300)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard, showsLineNumbers: numbered)
        coordinator.show(LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text)), generation: 1)
        try #require(textView.textLayoutManager).textViewportLayoutController.layoutViewport()
        let gutter = try #require(scrollView.verticalRulerView as? EditorGutter)
        return (textView, coordinator, gutter, window)
    }

    private func lines(_ count: Int) -> String {
        (1 ... count).map { "a\($0) = \($0);" }.joined(separator: "\n")
    }

    private func numbers(_ coordinator: SourceTextCoordinator, _ gutter: EditorGutter) -> [Int?] {
        gutter.rowsInView().map { coordinator.lineNumberLabel(for: $0)?.number }
    }

    private let font = EditorStyle.standard.font

    @Test func theRowsInViewAreNumberedFromOne() throws {
        let (_, coordinator, gutter, _) = try editor(lines(5))
        #expect(numbers(coordinator, gutter) == [1, 2, 3, 4, 5])
        #expect(gutter.numbersWidth == LineNumbers.columnWidth(lineCount: 5, font: LineNumbers.font(for: font), shown: true))
        #expect(gutter.ruleThickness == gutter.numbersWidth + EditorGutter.controlWidth(for: font))
    }

    @Test func theCaretsLineIsDrawnApart() throws {
        let (textView, coordinator, gutter, _) = try editor(lines(3))
        textView.setSelectedRange(NSRange(location: (textView.string as NSString).range(of: "a2").location, length: 0))
        #expect(gutter.rowsInView().map { coordinator.lineNumberLabel(for: $0)?.isCaretLine } == [false, true, false])
    }

    @Test func typingTheTenthLineWidensTheColumn() async throws {
        let (textView, coordinator, gutter, window) = try editor(lines(9))
        let nine = gutter.numbersWidth
        textView.setSelectedRange(NSRange(location: (textView.string as NSString).length, length: 0))
        textView.insertText("\nb = 1;", replacementRange: textView.selectedRange())
        try await Task.sleep(for: .milliseconds(50))
        #expect(gutter.numbersWidth > nine)
        #expect(gutter.ruleThickness == gutter.numbersWidth + EditorGutter.controlWidth(for: font))
        withExtendedLifetime((coordinator, window)) {}                     // the delegate, held weakly; the scroll view
    }

    /// TextKit lays the empty line after a final newline out in the last
    /// paragraph's fragment; it gets a row, and a number, of its own.
    @Test func theEmptyLastLineIsNumbered() throws {
        let (textView, coordinator, gutter, _) = try editor("a = 1;\nb = 2;\n")
        #expect(numbers(coordinator, gutter) == [1, 2, 3])
        let rows = gutter.rowsInView()
        #expect(zip(rows, rows.dropFirst()).allSatisfy { $0.frame.maxY <= $1.frame.minY + 0.5 })
        textView.setSelectedRange(NSRange(location: (textView.string as NSString).length, length: 0))
        #expect(rows.last.flatMap { coordinator.lineNumberLabel(for: $0)?.isCaretLine } == true)
    }

    @Test func turnedOffTheGutterHoldsOnlyItsControls() throws {
        let (_, coordinator, gutter, _) = try editor(lines(5))
        coordinator.update(revision: 0, style: .standard, showsLineNumbers: false)
        #expect(gutter.numbersWidth == 0)
        #expect(gutter.ruleThickness == EditorGutter.controlWidth(for: font))
        #expect(numbers(coordinator, gutter).allSatisfy { $0 == nil })
    }

    @Test func foldedLinesAreSkipped() throws {
        let text = "module m() {\n  cube(1);\n  cube(2);\n}\nsphere(1);\n"
        let (_, coordinator, gutter, _) = try editor(text)
        coordinator.perform(.foldAll)
        #expect(numbers(coordinator, gutter) == [1, 5, 6])
    }

    @Test func aWrappedLineHasOneNumber() throws {
        let (_, coordinator, gutter, _) = try editor("a = 1;\n" + String(repeating: "word ", count: 200) + "\nb = 2;")
        #expect(numbers(coordinator, gutter) == [1, 2, 3])
    }

    @Test func aRowNoLineStartsOnHasNoNumber() throws {
        let (_, coordinator, gutter, _) = try editor("a = 1;\rb = 2;\nc = 3;")
        #expect(numbers(coordinator, gutter) == [1, nil, 2])
    }

    /// The number sits on its line's baseline: the row's baseline is the text's.
    @Test func theNumberSitsOnTheLinesBaseline() throws {
        let (textView, _, gutter, _) = try editor(lines(3))
        let row = try #require(gutter.rowsInView().dropFirst().first)
        let glyph = textView.firstRect(forCharacterRange: NSRange(location: row.location, length: 1), actualRange: nil)
        let baselineOnScreen = gutter.window?.convertToScreen(
            gutter.convert(NSRect(x: 0, y: row.baseline, width: 1, height: 0), to: nil)).minY ?? 0
        // The glyph rectangle runs from the descender to the ascender around the baseline.
        #expect(abs(baselineOnScreen - (glyph.minY - font.descender)) < 1.5)
    }

    private func press(_ type: NSEvent.EventType, row: GutterRow, atX x: CGFloat, shift: Bool = false,
                       in gutter: EditorGutter, _ window: NSWindow) throws {
        let point = gutter.convert(NSPoint(x: x, y: row.frame.midY), to: nil)
        let event = try #require(NSEvent.mouseEvent(with: type, location: point, modifierFlags: shift ? [.shift] : [],
                                                    timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                    eventNumber: 0, clickCount: 1, pressure: 1))
        switch type {
        case .leftMouseDown: gutter.mouseDown(with: event)
        case .leftMouseDragged: gutter.mouseDragged(with: event)
        default: gutter.mouseUp(with: event)
        }
    }

    private func range(of line: String, in textView: NSTextView) -> NSRange {
        (textView.string as NSString).range(of: line)
    }

    @Test func aClickOnANumberSelectsItsLineNewlineIncluded() throws {
        let (textView, _, gutter, window) = try editor("a = 1;\nb = 2;\nc = 3;")
        let rows = gutter.rowsInView()
        try press(.leftMouseDown, row: rows[1], atX: 2, in: gutter, window)
        try press(.leftMouseUp, row: rows[1], atX: 2, in: gutter, window)
        #expect(textView.selectedRange() == range(of: "b = 2;\n", in: textView))
        try press(.leftMouseDown, row: rows[2], atX: 2, in: gutter, window)       // the last line has no newline
        #expect(textView.selectedRange() == range(of: "c = 3;", in: textView))
    }

    @Test func aDragSelectsEveryLineItCrossesEitherWay() throws {
        let (textView, _, gutter, window) = try editor(lines(5))
        let rows = gutter.rowsInView()
        try press(.leftMouseDown, row: rows[1], atX: 2, in: gutter, window)
        try press(.leftMouseDragged, row: rows[3], atX: 2, in: gutter, window)
        #expect(textView.selectedRange() == NSRange(location: rows[1].location, length: rows[4].location - rows[1].location))
        try press(.leftMouseDragged, row: rows[0], atX: 2, in: gutter, window)     // back up past where it began
        #expect(textView.selectedRange() == NSRange(location: 0, length: rows[2].location))
        try press(.leftMouseUp, row: rows[0], atX: 2, in: gutter, window)
        try press(.leftMouseDragged, row: rows[4], atX: 2, in: gutter, window)     // after the release, nothing
        #expect(textView.selectedRange() == NSRange(location: 0, length: rows[2].location))
    }

    @Test func aShiftClickJoinsTheLineToTheSelection() throws {
        let (textView, _, gutter, window) = try editor(lines(5))
        let rows = gutter.rowsInView()
        textView.setSelectedRange(NSRange(location: rows[0].location + 1, length: 0))
        try press(.leftMouseDown, row: rows[2], atX: 2, shift: true, in: gutter, window)
        #expect(textView.selectedRange() == NSRange(location: rows[0].location + 1, length: rows[3].location - 1))
    }

    @Test func aFoldedBlocksNumberSelectsTheWholeBlockAndLeavesItFolded() throws {
        let text = "module m() {\n  cube(1);\n  cube(2);\n}\nsphere(1);\n"
        let (textView, coordinator, gutter, window) = try editor(text)
        coordinator.perform(.foldAll)
        let first = try #require(gutter.rowsInView().first)
        try press(.leftMouseDown, row: first, atX: 2, in: gutter, window)
        #expect(textView.selectedRange() == range(of: "module m() {\n  cube(1);\n  cube(2);\n}\n", in: textView))
        #expect(coordinator.foldState.folds.count == 1)
    }

    @Test func aClickOnTheControlsStillFoldsAndSelectsNothing() throws {
        let text = "module m() {\n  cube(1);\n  cube(2);\n}\n"
        let (textView, coordinator, gutter, window) = try editor(text)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        let row = try #require(gutter.rowsInView().first)
        try press(.leftMouseDown, row: row, atX: gutter.numbersWidth + 2, in: gutter, window)
        #expect(coordinator.foldState.folds.count == 1)
        #expect(textView.selectedRange().length == 0)
    }
}
