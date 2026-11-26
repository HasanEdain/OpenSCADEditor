import Foundation
import Testing
@testable import SCADEditor

@Suite("SourceText — UTF-8, UTF-16 and line/column positions")
struct SourceTextTests {

    private func at(_ value: Int) -> SourceOffset { SourceOffset(utf8: value) }

    // MARK: Lines

    @Test func emptyTextIsOneEmptyLine() throws {
        let source = SourceText("")
        #expect(source.lineCount == 1)
        #expect(source.end == at(0))
        #expect(source.utf16Count == 0)
        let line = try #require(source.lineRange(1))
        #expect(line.isEmpty)
        #expect(source.position(of: at(0)) == SourcePosition(line: 1, column: 1))
    }

    @Test func aTrailingNewlineStartsAnEmptyLastLine() {
        let source = SourceText("a\n")
        #expect(source.lineCount == 2)
        #expect(source.lineRange(2)?.isEmpty == true)
        #expect(source.position(of: at(2)) == SourcePosition(line: 2, column: 1))
    }

    @Test func linesExcludeTheirLineEnding() throws {
        let source = SourceText("ab\r\ncd\nef")
        #expect(source.lineCount == 3)
        #expect(source.string(in: try #require(source.lineRange(1))) == "ab")
        #expect(source.string(in: try #require(source.lineRange(2))) == "cd")
        #expect(source.string(in: try #require(source.lineRange(3))) == "ef")
    }

    @Test func aLoneCarriageReturnIsNotALineBreak() throws {
        let source = SourceText("a\rb")
        #expect(source.lineCount == 1)
        #expect(source.string(in: try #require(source.lineRange(1))) == "a\rb")
    }

    @Test(arguments: [0, -1, 4, Int.min, Int.max])
    func linesOutsideTheTextDontExist(_ number: Int) {
        #expect(SourceText("a\nb\nc").lineRange(number) == nil)
    }

    // MARK: Line and column

    @Test func positionsCountLinesAndScalarsFromOne() {
        let source = SourceText("x = 1;\ny = é😀;")
        #expect(source.position(of: at(0)) == SourcePosition(line: 1, column: 1))
        #expect(source.position(of: at(7)) == SourcePosition(line: 2, column: 1))
        // "y = " is 4 bytes, é is 2, 😀 is 4.
        #expect(source.position(of: at(11)) == SourcePosition(line: 2, column: 5))
        #expect(source.position(of: at(13)) == SourcePosition(line: 2, column: 6))
        #expect(source.position(of: at(17)) == SourcePosition(line: 2, column: 7))
    }

    @Test func positionsRoundTripToOffsets() {
        let source = SourceText("x = 1;\ny = é😀;\n")
        for value in 0 ... source.bytes.count where source.isBoundary(at(value)) {
            let position = source.position(of: at(value))
            #expect(position.flatMap(source.offset(of:)) == at(value))
        }
    }

    @Test func aColumnPastTheLineEndDoesntExist() {
        let source = SourceText("ab\ncd")
        #expect(source.offset(of: SourcePosition(line: 1, column: 3)) == at(2))
        #expect(source.offset(of: SourcePosition(line: 1, column: 4)) == nil)
        #expect(source.offset(of: SourcePosition(line: 1, column: 0)) == nil)
        #expect(source.offset(of: SourcePosition(line: 3, column: 1)) == nil)
    }

    // MARK: UTF-16

    @Test func utf16CountsAnEmojiAsTwoUnits() {
        let source = SourceText("é😀a")
        #expect(source.utf16Count == 4)
        #expect(source.utf16Offset(of: at(2)) == 1)
        #expect(source.utf16Offset(of: at(6)) == 3)
        #expect(source.offset(utf16: 3) == at(6))
    }

    @Test func offsetsInsideACharacterHaveNoUTF16Offset() {
        let source = SourceText("é😀")
        #expect(source.utf16Offset(of: at(1)) == nil)
        #expect(source.utf16Offset(of: at(3)) == nil)
        #expect(source.offset(utf16: 2) == nil)
    }

    @Test(arguments: [-1, 99, Int.min, Int.max])
    func offsetsOutsideTheTextDontConvert(_ value: Int) {
        let source = SourceText("abc")
        #expect(source.utf16Offset(of: at(value)) == nil)
        #expect(source.offset(utf16: value) == nil)
        #expect(source.position(of: at(value)) == nil)
    }

    @Test func rangesConvertBothWays() throws {
        let source = SourceText("a\n😀bc")
        let range = try #require(SourceRange(start: at(2), end: at(7)))
        let utf16 = try #require(source.utf16Range(of: range))
        #expect(utf16 == NSRange(location: 2, length: 3))
        #expect(source.range(utf16: utf16) == range)
        #expect(source.range(utf16: NSRange(location: NSNotFound, length: 0)) == nil)
    }

    @Test func aBackwardsRangeCantBeMade() {
        #expect(SourceRange(start: at(3), end: at(2)) == nil)
    }

    /// Against Foundation's own UTF-16 view, on the fixture that holds é and 😀.
    @Test func matchesNSStringOnTheNonASCIIFixture() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Fixtures/Language/CommentsAndStrings/NonASCIIStrings.scad")
        let text = try String(contentsOf: file, encoding: .utf8)
        let source = SourceText(text)
        #expect(source.utf16Count == (text as NSString).length)
        for target in ["é", "😀", "café"] {
            let expected = (text as NSString).range(of: target)
            let start = try #require(source.offset(utf16: expected.location))
            let end = try #require(source.offset(utf16: NSMaxRange(expected)))
            #expect(source.string(in: try #require(SourceRange(start: start, end: end))) == target)
        }
    }
}
