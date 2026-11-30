import AppKit
import Testing
@testable import SCADEditor

/// Tabs end on whole columns, every `TabStops` width without end, as laid
/// out and as the dimming past the guide counts them, so the two agree.
@MainActor
@Suite("Tab stops — on whole columns, laid out and dimmed alike", .serialized)
final class TabStopsTests {

    // MARK: Counting

    @Test(arguments: [
        (0, 4, 4), (1, 4, 4), (3, 4, 4), (4, 4, 8), (5, 2, 6), (7, 8, 8), (8, 8, 16),
    ])
    func aTabReachesTheNextStop(_ column: Int, _ width: Int, _ next: Int) {
        #expect(TabStops.column(after: unichar(UInt8(ascii: "\t")), at: column, width: width) == next)
    }

    @Test func anythingElseTakesOneColumn() {
        #expect(TabStops.column(after: unichar(UInt8(ascii: "x")), at: 7, width: 4) == 8)
        #expect(TabStops.column(after: unichar(UInt8(ascii: " ")), at: 0, width: 8) == 1)
    }

    @Test(arguments: [
        ("\t\tabcdef", 10, 4, [NSRange(location: 4, length: 4)]),       // 2 tabs reach 8; c starts at 10
        ("\t\tabcdef", 10, 2, []),                                    // 2 tabs reach 4; f ends at 10
        ("\t\tabcdef", 10, 8, [NSRange(location: 2, length: 6)]),       // 2 tabs reach 16, past the guide
        ("ab\tcd", 4, 4, [NSRange(location: 3, length: 2)]),            // the tab ends on the guide
        ("abcdefghi\tx", 8, 4, [NSRange(location: 8, length: 3)]),      // a tab past the guide is dimmed with the rest
        ("\t", 2, 4, []),                                               // a tab alone, nothing starts past it
        ("0123456789ab", 10, 4, [NSRange(location: 10, length: 2)]),    // no tabs: as before
    ])
    func dimmingStartsAtTheFirstCharacterPastTheGuide(_ text: String, _ column: Int, _ width: Int, _ expected: [NSRange]) {
        let ns = text as NSString
        #expect(ColumnGuide.pastGuide(in: ns, lines: NSRange(location: 0, length: ns.length), column: column,
                                      tabWidth: width) == expected)
    }

    // MARK: Laid out

    private let editor = CompletionHarness()

    /// Where `character` (UTF-16) is drawn, in columns from the text's start.
    private func column(of character: Int) throws -> CGFloat {
        let textView = editor.textView
        let rect = try #require(textView.segmentRects(for: NSRange(location: character, length: 1)).first)
        let font = try #require(textView.font)
        let start = ColumnGuide.x(column: 0, font: font, textOriginX: textView.textContainerOrigin.x,
                                  padding: textView.textContainer?.lineFragmentPadding ?? 0)
        return (rect.minX - start) / ColumnGuide.characterWidth(of: font)
    }

    /// The most columns a line of tabs may reach and still fit the harness's
    /// window unwrapped; past AppKit's 12 default stops where the width allows.
    private static let unwrappedColumns = 52

    @Test(arguments: TabStops.widths)
    func tabsAreLaidOutToWholeColumns(_ width: Int) throws {
        let many = Self.unwrappedColumns / width
        editor.start("\tx\n\t\tx\nab\tx\n" + String(repeating: "\t", count: many) + "x\n")
        editor.coordinator.update(revision: 0, style: .standard, tabWidth: width)
        editor.textView.layoutSubtreeIfNeeded()
        let text = editor.textView.string as NSString
        var xs: [Int] = []
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: .byLines) { _, line, _, _ in
            xs.append(text.range(of: "x", range: line).location)
        }
        let expected = [width, 2 * width, ((2 / width) + 1) * width, many * width].map(CGFloat.init)
        for (x, column) in zip(xs, expected) {
            let laidOut = try self.column(of: x)
            #expect(abs(laidOut - column) < 0.01, "x at \(laidOut), not \(column)")
        }
    }

    @Test func textTypedOrPastedLaterHasTheStopsToo() throws {
        editor.start("")
        editor.coordinator.update(revision: 0, style: .standard, tabWidth: 8)
        editor.type("\tx")
        editor.textView.insertText("\n\ty", replacementRange: editor.textView.selectedRange())
        editor.textView.layoutSubtreeIfNeeded()
        let text = editor.textView.string as NSString
        #expect(abs(try column(of: text.range(of: "x").location) - 8) < 0.01)
        #expect(abs(try column(of: text.range(of: "y").location) - 8) < 0.01)
    }

    /// A marked line's row is the base style with spacing: its tabs stay on stops.
    @Test func aMarkedLinesRowKeepsItsTabStops() throws {
        editor.start("\tx\n\ty\n")
        editor.coordinator.update(revision: 0, style: .standard, tabWidth: 8)
        let row: CGFloat = 20
        editor.coordinator.giveRows(to: [0: row], in: editor.textView)
        let storage = try #require(editor.textView.textStorage)
        let marked = try #require(storage.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
        let plain = try #require(storage.attribute(.paragraphStyle, at: 3, effectiveRange: nil) as? NSParagraphStyle)
        #expect(marked.paragraphSpacing == row)
        #expect(marked.defaultTabInterval == plain.defaultTabInterval)
        #expect(plain.defaultTabInterval == 8 * ColumnGuide.characterWidth(of: EditorStyle.standard.font))
        // Taken away, the line keeps the stops.
        editor.coordinator.giveRows(to: [:], in: editor.textView)
        let unmarked = try #require(storage.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
        #expect(unmarked.paragraphSpacing == 0)
        #expect(unmarked.defaultTabInterval == plain.defaultTabInterval)
    }
}
