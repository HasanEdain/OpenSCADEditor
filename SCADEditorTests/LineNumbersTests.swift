import AppKit
import Testing
@testable import SCADEditor

/// The numbers' column: as wide as the last line's number needs.
@Suite("Line numbers — the column's width")
struct LineNumbersTests {

    @Test(arguments: [(0, 1), (1, 1), (9, 1), (10, 2), (99, 2), (100, 3), (-12, 2), (Int.max, 19), (Int.min, 19)])
    func digits(_ number: Int, _ digits: Int) {
        #expect(LineNumbers.digits(of: number) == digits)
    }

    private let font = LineNumbers.font(for: EditorStyle.standard.font)

    @Test func theColumnWidensOnlyWhenTheLastNumberGainsADigit() {
        let nine = LineNumbers.columnWidth(lineCount: 9, font: font, shown: true)
        #expect(LineNumbers.columnWidth(lineCount: 1, font: font, shown: true) == nine)
        let ten = LineNumbers.columnWidth(lineCount: 10, font: font, shown: true)
        #expect(ten > nine)
        #expect(LineNumbers.columnWidth(lineCount: 99, font: font, shown: true) == ten)
    }

    @Test func hiddenTheColumnHasNoWidth() {
        #expect(LineNumbers.columnWidth(lineCount: 500, font: font, shown: false) == 0)
    }

    @Test func theFontIsTheEditorsSmallerWithDigitsOneWidth() {
        let editor = EditorStyle.standard.font
        #expect(abs(font.pointSize - editor.pointSize * LineNumbers.fontScale) < 0.01)
        let widths = (0 ... 9).map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
        #expect(Set(widths).count == 1)
    }
}
