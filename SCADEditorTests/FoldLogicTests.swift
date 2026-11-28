import Foundation
import Testing
@testable import SCADEditor

/// What folds (bracket pairs and block comments spanning lines, one span
/// per opening line, the largest) and how folds move with edits, open
/// with an edit or selection inside, and count their lines.
@Suite("Folding — what folds, and folds through edits")
struct FoldLogicTests {

    private func spans(_ text: String) -> [FoldSpan] {
        let tokens = LiveTokens(SourceText(text))
        return FoldSpans.spans(tokens: tokens, pairs: BracketPairs(counting: tokens.tokens))
    }

    /// Each span as the text it hides.
    private func hidden(_ text: String) -> [String] {
        spans(text).map { (text as NSString).substring(with: $0.hidden) }
    }

    @Test func aBlockSpanningLinesHidesTheLinesBetween() {
        #expect(hidden("module m() {\n  cube(1);\n  sphere(2);\n}\n") == ["  cube(1);\n  sphere(2);\n}\n"])
        #expect(spans("module m() {\n  cube(1);\n  sphere(2);\n}\n").map(\.closing) == ["}"])
        #expect(spans("module m() {\n  cube(1);\n  sphere(2);\n}\n").map(\.lineCount) == [3])
    }

    @Test(arguments: ["a = [1, 2];\n", "f(1,\n  2);\n", "{\n}\n", ""])
    func nothingFoldsWithoutALineBetweenTheBrackets(_ text: String) {
        #expect(spans(text).isEmpty)
    }

    @Test func everyKindOfBracketFolds() {
        #expect(hidden("p = [\n  1,\n];\nf(\n  2\n);\n") == ["  1,\n];\n", "  2\n);\n"])
        #expect(spans("p = [\n  1,\n];\n").map(\.closing) == ["];"])
    }

    @Test func aBlockCommentSpanningLinesFolds() {
        #expect(hidden("/* one\n   two\n*/\nx = 1;\n") == ["   two\n*/\n"])
        #expect(spans("/* one */\n").isEmpty)
    }

    /// A closing line with more code on it stays shown, so the fold hides
    /// nothing outside it.
    @Test func aClosingLineSharedWithOtherCodeStaysShown() {
        let text = "if (a) {\n  x();\n} else {\n  y();\n}\n"
        #expect(hidden(text) == ["  x();\n", "  y();\n}\n"])
        #expect(spans(text).map(\.closing) == [nil, "}"])
        #expect(spans("f(\n  1\n) + 2;\n").first?.closing == nil)
    }

    @Test func bracketsInStringsAndCommentsDontFold() {
        #expect(spans("s = \"{\n\n}\";\n").isEmpty)
    }

    @Test func oneSpanPerOpeningLineTheLargest() {
        let text = "a = [[\n  1\n],\n  2\n];\n"
        #expect(hidden(text) == ["  1\n],\n  2\n];\n"])
    }

    @Test func nestedBlocksEachFoldFromTheirOwnLine() {
        let text = "module m() {\n  if (true) {\n    cube(1);\n  }\n}\n"
        #expect(hidden(text) == ["  if (true) {\n    cube(1);\n  }\n}\n", "    cube(1);\n  }\n"])
        let outer = spans(text)[0]
        #expect(outer.covers(0) && outer.covers((text as NSString).length - 2) && !outer.covers((text as NSString).length))
    }

    // MARK: Fold state

    private let span = FoldSpan(openingLineStart: 0, hidden: NSRange(location: 13, length: 22), end: 37, closing: nil,
                                lineCount: 2)

    @Test func foldingHidesItsLinesOnly() {
        var state = FoldState()
        state.fold(span)
        #expect(state.isFolded(span))
        #expect(state.hides(lineStartingAt: 13) && state.hides(lineStartingAt: 24))
        #expect(!state.hides(lineStartingAt: 0) && !state.hides(lineStartingAt: 35))
        state.fold(span)
        #expect(state.folds.count == 1)                                    // folding twice is once
        #expect(state.folds.first?.lineCount == 2)
        state.unfold(span)
        #expect(state.isEmpty)
    }

    @Test func aSelectionReachingIntoAFoldOpensIt() {
        var state = FoldState()
        state.fold(span)
        let openingLineEnd = state.reveal(NSRange(location: 12, length: 0))
        let closingLine = state.reveal(NSRange(location: 35, length: 0))
        #expect(!openingLineEnd && !closingLine)
        let hiddenLine = state.reveal(NSRange(location: 20, length: 0))
        #expect(hiddenLine)
        state.fold(span)
        let selectionInto = state.reveal(NSRange(location: 5, length: 10))
        #expect(selectionInto)
    }

    @Test(arguments: [
        (NSRange(location: 3, length: 2), 2, 15),     // typed on the opening line: moves
        (NSRange(location: 12, length: 1), 1, 14),    // typed just before its newline: moves
        (NSRange(location: 40, length: 1), 1, 13),    // after it: stays
        (NSRange(location: 35, length: 1), 1, 13),    // on the closing line: stays
    ])
    func editsOutsideMoveOrKeepIt(_ range: NSRange, _ delta: Int, _ location: Int) {
        var state = FoldState()
        state.fold(span)
        let opened = state.textEdited(in: range, changeInLength: delta)
        #expect(!opened)
        #expect(state.folds.first?.hidden == NSRange(location: location, length: 22))
    }

    @Test(arguments: [
        (NSRange(location: 20, length: 1), 1),        // typed on a hidden line
        (NSRange(location: 12, length: 0), -1),       // the opening line's newline deleted
        (NSRange(location: 34, length: 0), -1),       // the last hidden line's newline deleted
        (NSRange(location: 0, length: 0), -40),       // all of it deleted
    ])
    func anEditTouchingItOpensIt(_ range: NSRange, _ delta: Int) {
        var state = FoldState()
        state.fold(span)
        let opened = state.textEdited(in: range, changeInLength: delta)
        #expect(opened)
        #expect(state.isEmpty)
    }
}
