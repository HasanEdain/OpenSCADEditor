import Testing
@testable import SCADEditor

/// Where lines start, for the gutter's numbers: lines end at `\n` only.
@Suite("Line starts — numbering the lines shown")
struct LineStartsTests {

    @Test func emptyTextIsOneEmptyLine() {
        let starts = LineStarts("")
        #expect(starts.count == 1)
        #expect(starts.number(ofLineStartingAt: 0) == 1)
        #expect(starts.number(ofLineHolding: 0) == 1)
    }

    @Test func eachNewlineStartsALineAndATrailingOneAnEmptyLast() {
        let starts = LineStarts("a\nbc\n")
        #expect(starts.count == 3)
        #expect(starts.number(ofLineStartingAt: 2) == 2)
        #expect(starts.number(ofLineStartingAt: 5) == 3)
        #expect(starts.number(ofLineStartingAt: 3) == nil)              // inside line 2
    }

    @Test func aPlaceIsOnTheLineItFollowsOrStarts() {
        let starts = LineStarts("a\nbc\nd")
        #expect(starts.number(ofLineHolding: 1) == 1)                   // the newline itself
        #expect(starts.number(ofLineHolding: 2) == 2)
        #expect(starts.number(ofLineHolding: 4) == 2)
        #expect(starts.number(ofLineHolding: 5) == 3)
        #expect(starts.number(ofLineHolding: 100) == 3)                 // past the end
        #expect(starts.number(ofLineHolding: -1) == 1)
    }

    @Test func aLoneReturnOrLineSeparatorStartsNoLine() {
        let starts = LineStarts("a\rb\u{2028}c\r\nd")
        #expect(starts.count == 2)
        #expect(starts.number(ofLineStartingAt: 2) == nil)
        #expect(starts.number(ofLineStartingAt: 4) == nil)
        #expect(starts.number(ofLineStartingAt: 7) == 2)
    }

    @Test func aLineEndsAfterItsNewlineAndTheLastAtTheTextsEnd() {
        let starts = LineStarts("a\nbc\nd")
        #expect(starts.end(ofLineHolding: 0) == 2)
        #expect(starts.end(ofLineHolding: 3) == 5)
        #expect(starts.end(ofLineHolding: 5) == 6)
        #expect(LineStarts("").end(ofLineHolding: 0) == 0)
        #expect(LineStarts("a\n").end(ofLineHolding: 2) == 2)             // the empty last line
    }

    @Test func offsetsAreUTF16() {
        let starts = LineStarts("é😀\nx")                               // 1 + 2 + 1 units
        #expect(starts.number(ofLineStartingAt: 4) == 2)
    }
}
