import Foundation
import Testing
@testable import SCADEditor

/// The lines coloring reaches: those in view, and a screen's worth above and below.
@Suite("Coloring reach — the lines in view and a screen either side")
struct ColoringReachTests {

    /// Ten lines, "line 0" to "line 9", each ended by a return.
    private static let text = (0 ..< 10).map { "line \($0)\n" }.joined() as NSString
    private static let lineLength = 7

    /// The offsets of lines `first ..< end`.
    private func lines(_ first: Int, _ end: Int) -> NSRange {
        NSRange(location: first * Self.lineLength, length: (end - first) * Self.lineLength)
    }

    private func reach(_ first: Int, _ end: Int, in text: NSString = Self.text) -> NSRange {
        let shown = lines(first, end)
        return ColoringReach.lines(around: shown.location ..< NSMaxRange(shown), in: text)
    }

    @Test func theLinesInViewReachAsManyAgainEachWay() {
        #expect(reach(4, 6) == lines(2, 8))
    }

    @Test func theReachStopsAtTheStartAndTheEnd() {
        #expect(reach(0, 2) == lines(0, 4))
        #expect(reach(8, 10) == lines(6, 10))
        #expect(reach(0, 10) == lines(0, 10))
    }

    @Test func aPartLineInViewIsAWholeLine() {
        let inside = 4 * Self.lineLength + 2
        #expect(ColoringReach.lines(around: inside ..< inside + 1, in: Self.text) == lines(3, 6))
    }

    @Test func aViewPastTheEndIsHeldToTheText() {
        // The viewport's range runs one past its last character.
        let length = Self.text.length
        #expect(ColoringReach.lines(around: length - 1 ..< length + 1, in: Self.text) == lines(8, 10))
        #expect(ColoringReach.lines(around: length + 5 ..< length + 9, in: Self.text).location <= length)
    }

    @Test func anEmptyTextReachesNothing() {
        #expect(ColoringReach.lines(around: 0 ..< 1, in: "") == NSRange(location: 0, length: 0))
    }

    @Test func aSingleLineWithoutAReturnIsItself() {
        #expect(ColoringReach.lines(around: 0 ..< 3, in: "cube(1);") == NSRange(location: 0, length: 8))
    }

    @Test func linesAreCountedInUTF16() {
        // "é😀" is 3 UTF-16 units; each line is "é😀\n", 4 long.
        let text = String(repeating: "é😀\n", count: 6) as NSString
        #expect(ColoringReach.lines(around: 8 ..< 12, in: text) == NSRange(location: 4, length: 12))
    }
}
