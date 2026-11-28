import AppKit

/// The gutter's line numbers (`LineNumbers`): each line in view numbered on
/// its first row, right-aligned left of the controls, the caret's line in
/// the primary label color and the rest in the secondary. A row no line
/// starts on (after a lone `\r`, which TextKit lays out as a paragraph) has
/// no number. Lines hidden by a fold aren't in view, so the numbers skip them.
extension SourceTextCoordinator {

    /// Where the lines of the text shown start: found once per edit, when first asked.
    var lineStarts: LineStarts {
        if let cached = lineStartsCache, cached.editCount == editCount { return cached.starts }
        let starts = LineStarts(textView?.string ?? "")
        lineStartsCache = (editCount, starts)
        return starts
    }

    /// Sizes the gutter for the font and the file's last line number.
    func sizeGutter() {
        guard let gutter, let font = textView?.font else { return }
        let width = LineNumbers.columnWidth(lineCount: lineStarts.count, font: LineNumbers.font(for: font),
                                            shown: showsLineNumbers)
        gutter.size(for: font, numbersWidth: width)
        gutter.needsDisplay = true
    }

    /// After an edit: the numbers below it move, and the column may widen.
    func lineNumbersEdited() {
        guard showsLineNumbers else { return }
        sizeGutter()
    }

    /// After the caret moves: the line drawn apart, when it changed.
    func lineNumbersCaretMoved() {
        guard showsLineNumbers, let textView else { return }
        let line = lineStarts.number(ofLineHolding: textView.selectedRange().location)
        guard line != numberedCaretLine else { return }
        numberedCaretLine = line
        gutter?.needsDisplay = true
    }

    /// What `row` shows: its line's number and whether the caret is on that
    /// line; `nil` when numbers are off or no line starts on the row.
    func lineNumberLabel(for row: GutterRow) -> (number: Int, isCaretLine: Bool)? {
        guard showsLineNumbers, let number = lineStarts.number(ofLineStartingAt: row.location) else { return nil }
        let caret = textView.map { lineStarts.number(ofLineHolding: $0.selectedRange().location) }
        return (number, number == caret)
    }

    func drawLineNumber(for row: GutterRow) {
        guard let gutter, let font = textView?.font, let label = lineNumberLabel(for: row) else { return }
        let numberFont = LineNumbers.font(for: font)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: numberFont,
            .foregroundColor: label.isCaretLine ? NSColor.labelColor : NSColor.secondaryLabelColor,
        ]
        let text = String(label.number) as NSString
        let size = text.size(withAttributes: attributes)
        // Drawn from its baseline up, on the line's own baseline.
        let origin = NSPoint(x: gutter.numbersWidth - LineNumbers.padding - size.width,
                             y: row.baseline - numberFont.ascender)
        text.draw(at: origin, withAttributes: attributes)
    }
}
