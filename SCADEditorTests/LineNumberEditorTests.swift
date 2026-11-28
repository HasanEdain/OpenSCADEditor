import AppKit
import Testing
@testable import SCADEditor

/// Line numbers in the editor's gutter: each line in view numbered on its
/// first row, the caret's apart, skipping folded lines; the column follows
/// the last line number and the setting, and doesn't take clicks.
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

    @Test func aClickOnTheNumbersFoldsNothingAndOnTheControlsFolds() throws {
        let text = "module m() {\n  cube(1);\n  cube(2);\n}\n"
        let (_, coordinator, gutter, window) = try editor(text)
        let row = try #require(gutter.rowsInView().first)
        func click(atX x: CGFloat) throws {
            let point = gutter.convert(NSPoint(x: x, y: row.frame.midY), to: nil)
            let event = try #require(NSEvent.mouseEvent(with: .leftMouseDown, location: point, modifierFlags: [],
                                                        timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                        eventNumber: 0, clickCount: 1, pressure: 1))
            gutter.mouseDown(with: event)
        }
        try click(atX: gutter.numbersWidth / 2)
        #expect(coordinator.foldState.isEmpty)
        try click(atX: gutter.numbersWidth + 2)
        #expect(coordinator.foldState.folds.count == 1)
    }
}
