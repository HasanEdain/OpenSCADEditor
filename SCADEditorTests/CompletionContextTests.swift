import Foundation
import Testing
@testable import SCADEditor

/// Where the caret is, for completion: what can be written there, and the
/// name typed so far. `‸` marks the caret in each text.
@Suite("Completion context — what can be written at the caret")
struct CompletionContextTests {

    private static let caret = "‸"

    private func context(_ marked: String) throws -> CompletionContext {
        let text = marked.replacingOccurrences(of: Self.caret, with: "")
        let index = try #require(marked.range(of: Self.caret)).lowerBound
        let caret = marked[..<index].utf16.count
        return try #require(CompletionContext.at(caret, in: LiveTokens(SourceText(text))))
    }

    @Test(arguments: [
        "‸", "cu‸", "x = 1;\ncu‸", "translate([1, 0, 0]) cu‸", "module m() {\n  cu‸\n}",
        "if (a) x(); else cu‸", "for (i = [0:2]) cu‸", "#cu‸", "!cu‸", "*cu‸", "%cu‸", "x = 1; !cu‸",
        "use <a.scad>\ncu‸", "{ cu‸ }", "module m() cu‸", "translate(v) rotate(r) cu‸", "let(a = 1) cu‸",
        "if (f(1)) cu‸", "module m(a = f(1)) cu‸",
    ])
    func whereAStatementStarts(_ marked: String) throws {
        #expect(try context(marked).place == .statement, "\(marked)")
    }

    @Test(arguments: [
        "x = cu‸", "cube(si‸", "v = [for (i = [0:3]) i‸]", "v = [if (a) b‸]", "x = !a‸", "x = a * b‸",
        "x = a % b‸", "function f(x) = x‸", "module m(a = b‸) {}", "for (i = 0; i < 3; i‸", "x = a ? b‸",
        "x = let(a = 1) a‸", "cube([1, si‸", "x = function(n) n‸", "x = f(1) + g‸", "x = a ? let(b = 1) b‸",
    ])
    func insideAnExpression(_ marked: String) throws {
        #expect(try context(marked).place == .expression, "\(marked)")
    }

    @Test(arguments: ["$f‸", "x = $f‸", "cube($f‸", "$‸"])
    func afterADollar(_ marked: String) throws {
        #expect(try context(marked).place == .dollar, "\(marked)")
    }

    @Test(arguments: [
        "// cu‸", "s = \"cu‸\";", "/* cu‸ */", "/* cu‸", "module cu‸", "function f‸", "x = v.x‸",
        "use <li‸", "include <li‸", "x = 12‸", "x = 1e‸", "x = 2ab‸",
    ])
    func whereNothingCompletes(_ marked: String) throws {
        #expect(try context(marked).place == .none, "\(marked)")
    }

    @Test func theWordIsWhatIsTypedUpToTheCaret() throws {
        let typed = try context("x = 1;\ncu‸")
        #expect(typed.word == "cu")
        #expect(typed.wordRange == NSRange(location: 7, length: 2))
        #expect(typed.wordStart == SourceOffset(utf8: 7))
        let middle = try context("cu‸be(1);")
        #expect(middle.word == "cu")
        #expect(middle.wordRange == NSRange(location: 0, length: 2))
        let none = try context("x = ‸")
        #expect(none.word.isEmpty)
        #expect(none.wordRange == NSRange(location: 4, length: 0))
    }

    @Test func aKeywordBeingTypedIsAWordToo() throws {
        let typed = try context("x = tru‸")
        #expect(typed.word == "tru")
        #expect(try context("le‸").word == "le")
        #expect(try context("let‸").word == "let")
    }

    @Test func offsetsCountUTF8AndUTF16Apart() throws {
        let typed = try context("é = 1; x = a‸")                       // é: 2 bytes, 1 unit
        #expect(typed.wordRange == NSRange(location: 11, length: 1))
        #expect(typed.wordStart == SourceOffset(utf8: 12))
    }

    @Test func aCaretOutsideTheTextHasNoContext() {
        #expect(CompletionContext.at(5, in: LiveTokens(SourceText("ab"))) == nil)
        #expect(CompletionContext.at(-1, in: LiveTokens(SourceText("ab"))) == nil)
    }
}
