import AppKit
import Testing
@testable import SCADEditor

/// What typing a bracket or quote becomes: a closer after the caret where
/// the next character allows, a wrapped selection, a step past an inserted
/// closer, both of a pair deleted; nothing inside a string or comment.
@Suite("Auto-closing — what a bracket or quote keystroke becomes")
struct AutoClosingTests {

    private func caret(_ location: Int) -> NSRange { NSRange(location: location, length: 0) }

    private func typing(_ typed: String, at location: Int, in text: String, closing: AutoClosing = AutoClosing(),
                        inStringOrComment: Bool = false) -> AutoClosing.Edit? {
        closing.typing(typed, selection: caret(location), in: text as NSString, inStringOrComment: inStringOrComment)
    }

    @Test(arguments: [("(", "()"), ("[", "[]"), ("{", "{}"), ("\"", "\"\"")])
    func anOpenerClosesAtTheEndOfALine(_ typed: String, _ pair: String) {
        #expect(typing(typed, at: 4, in: "cube\nx") == .replace(caret(4), with: pair, selection: caret(5)))
    }

    @Test(arguments: ["", " x", "\tx", ")", "]", "}", ";", ","])
    func itClosesBeforeASpaceAClosingBracketOrSeparator(_ after: String) {
        let text = "a = " + after
        #expect(typing("[", at: 4, in: text) == .replace(caret(4), with: "[]", selection: caret(5)))
    }

    @Test(arguments: ["x", "1", "(", "\"", "$", "é"])
    func itDoesntCloseBeforeOtherCode(_ after: String) {
        #expect(typing("(", at: 0, in: after) == nil)
    }

    @Test func nothingClosesInAStringOrComment() {
        #expect(typing("(", at: 3, in: "// \n", inStringOrComment: true) == nil)
        #expect(typing("\"", at: 2, in: "\"ab\"", inStringOrComment: true) == nil)
    }

    @Test(arguments: ["a", ")", "ab", ""])
    func otherKeystrokesAreTheTextViewsOwn(_ typed: String) {
        #expect(typing(typed, at: 0, in: "") == nil)
    }

    @Test func aSelectionIsWrappedAndStaysSelected() {
        let closing = AutoClosing()
        let edit = closing.typing("(", selection: NSRange(location: 4, length: 3), in: "a = b+c;" as NSString,
                                  inStringOrComment: false)
        #expect(edit == .replace(NSRange(location: 4, length: 3), with: "(b+c)", selection: NSRange(location: 5, length: 3)))
    }

    @Test func typingAnInsertedCloserStepsPastIt() {
        var closing = AutoClosing()
        closing.inserted(openerAt: 4)                                       // "cube()" with the caret at 5
        #expect(typing(")", at: 5, in: "cube()", closing: closing) == .moveCaret(to: 6))
        #expect(typing("]", at: 5, in: "cube()", closing: closing) == nil)  // not its closer
    }

    @Test func aCloserTheUserTypedIsNeverSteppedPast() {
        #expect(typing(")", at: 5, in: "cube()") == nil)
    }

    @Test func anInsertedQuoteIsSteppedPastToo() {
        var closing = AutoClosing()
        closing.inserted(openerAt: 0)
        #expect(typing("\"", at: 1, in: "\"\"", closing: closing, inStringOrComment: true) == .moveCaret(to: 2))
    }

    @Test func deletingBetweenAnInsertedPairRemovesBoth() {
        var closing = AutoClosing()
        closing.inserted(openerAt: 4)
        let text = "cube()" as NSString
        #expect(closing.deleting(NSRange(location: 4, length: 1), selection: caret(5), in: text)
                == .replace(NSRange(location: 4, length: 2), with: "", selection: caret(4)))
        #expect(AutoClosing().deleting(NSRange(location: 4, length: 1), selection: caret(5), in: text) == nil)
        #expect(closing.deleting(NSRange(location: 3, length: 1), selection: caret(4), in: text) == nil)
    }

    @Test func leavingThePairForgetsIt() {
        var closing = AutoClosing()
        closing.inserted(openerAt: 4)
        closing.caretMoved(to: caret(5))
        #expect(closing.inserted.count == 1)                                // still between
        closing.caretMoved(to: caret(6))
        #expect(closing.inserted.isEmpty)                                   // past the closer
        closing.inserted(openerAt: 4)
        closing.caretMoved(to: NSRange(location: 5, length: 0 + 1))
        #expect(closing.inserted.isEmpty)                                   // a selection leaves it
    }

    @Test func editsMoveThePairsAndOneOverItForgetsIt() {
        var closing = AutoClosing()
        closing.inserted(openerAt: 4)                                       // ( at 4, ) at 5
        closing.textEdited(in: NSRange(location: 5, length: 2), changeInLength: 2)   // typed inside
        #expect(closing.inserted == [AutoClosing.Pair(open: 4, close: 7)])
        closing.textEdited(in: NSRange(location: 0, length: 1), changeInLength: 1)   // typed before
        #expect(closing.inserted == [AutoClosing.Pair(open: 5, close: 8)])
        closing.textEdited(in: NSRange(location: 20, length: 1), changeInLength: 1)  // after: untouched
        #expect(closing.inserted == [AutoClosing.Pair(open: 5, close: 8)])
        closing.textEdited(in: NSRange(location: 4, length: 0), changeInLength: -6)  // deleted over it
        #expect(closing.inserted.isEmpty)
    }

    @Test func tokensTellAStringOrCommentFromCode() {
        let text = "a = \"s\"; // c\n/* b */ x"
        let tokens = LiveTokens(SourceText(text))
        #expect(tokens.isInStringOrComment(at: 5))                          // inside "s"
        #expect(!tokens.isInStringOrComment(at: 4))                         // before its quote
        #expect(!tokens.isInStringOrComment(at: 7))                         // after it
        #expect(tokens.isInStringOrComment(at: 13))                         // a line comment's end
        #expect(tokens.isInStringOrComment(at: 17))                         // inside /* */
        #expect(!tokens.isInStringOrComment(at: 21))                        // after it
        #expect(!tokens.isInStringOrComment(at: 0))
    }
}
