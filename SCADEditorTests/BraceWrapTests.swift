import Foundation
import Testing
@testable import SCADEditor

/// What `{` typed directly before a complete statement becomes: that
/// statement wrapped in a block, or `nil` where `{` pairs as before.
@Suite("Brace wrap — `{` before a statement wraps it")
struct BraceWrapTests {

    private static let indent = "    "

    /// The text after `{` is typed at the `|` in `marked`, the `|` after
    /// marking the caret; `nil` if it doesn't wrap.
    private func typed(_ marked: String, indent: String = indent) -> String? {
        let parts = marked.components(separatedBy: "|")
        guard parts.count == 2 else { Issue.record("no single caret in \(marked)"); return nil }
        let text = parts.joined()
        let caret = (parts[0] as NSString).length
        guard let wrap = BraceWrap.typing(at: caret, in: Parser.parse(SourceText(text)), indent: indent) else {
            return nil
        }
        let result = (text as NSString).replacingCharacters(in: wrap.range, with: wrap.text) as NSString
        return result.replacingCharacters(in: NSRange(location: wrap.caret, length: 0), with: "|")
    }

    @Test func aOneLineStatementMovesOntoItsOwnLine() {
        #expect(typed("|cube(10);\n") == "{|\n    cube(10);\n}\n")
    }

    @Test func theCloserTakesTheCaretLinesIndentation() {
        #expect(typed("  |cube(10);") == "  {|\n      cube(10);\n  }")
        #expect(typed("\t|cube(10);") == "\t{|\n\t    cube(10);\n\t}")
    }

    @Test func aChainIsWrappedWhole() {
        #expect(typed("|translate([1, 0, 0])\n    rotate(45) cube(1);") ==
                "{|\n    translate([1, 0, 0])\n        rotate(45) cube(1);\n}")
    }

    @Test func aChildOfAChainIsWrappedAlone() {
        #expect(typed("translate([1, 0, 0]) |cube(1);") == "translate([1, 0, 0]) {|\n    cube(1);\n}")
    }

    @Test func aBlockIsWrappedWithItsLinesMovedIn() {
        #expect(typed("|union() {\n    cube(1);\n}") == "{|\n    union() {\n        cube(1);\n    }\n}")
    }

    @Test func aNestedStatementWrapsAtItsOwnDepth() {
        #expect(typed("module m() {\n    |cube(1);\n}") == "module m() {\n    {|\n        cube(1);\n    }\n}")
    }

    @Test func aModifierIsWrappedWithItsStatement() {
        #expect(typed("|#cube(1);") == "{|\n    #cube(1);\n}")
    }

    @Test func anIfIsWrappedWithItsElse() {
        #expect(typed("|if (a) cube(1);\nelse sphere(1);") == "{|\n    if (a) cube(1);\n    else sphere(1);\n}")
    }

    @Test func aCommentAfterItOnItsLineMovesInWithIt() {
        #expect(typed("|cube(1); // lid\nnext();") == "{|\n    cube(1); // lid\n}\nnext();")
        #expect(typed("|cube(1); /* a */ // b") == "{|\n    cube(1); /* a */ // b\n}")
    }

    @Test func aCommentOnTheNextLineStaysOut() {
        #expect(typed("|cube(1);\n// next") == "{|\n    cube(1);\n}\n// next")
    }

    @Test func codeAfterItOnItsLineStaysAfterTheCloser() {
        #expect(typed("|cube(1); sphere(1);") == "{|\n    cube(1);\n} sphere(1);")
    }

    @Test func aBlankLineInsideGainsNoSpaces() {
        #expect(typed("|union() {\n    cube(1);\n\n    sphere(1);\n}") ==
                "{|\n    union() {\n        cube(1);\n\n        sphere(1);\n    }\n}")
    }

    @Test func aLineStartingInsideAStringIsNotMovedIn() {
        #expect(typed("|echo(\"a\nb\");") == "{|\n    echo(\"a\nb\");\n}")
    }

    @Test func theIndentIsTheOneGiven() {
        #expect(typed("|cube(1);", indent: "\t") == "{|\n\tcube(1);\n}")
        #expect(typed("|cube(1);", indent: "  ") == "{|\n  cube(1);\n}")
    }

    @Test func nonASCIIBeforeTheCaretCountsInUTF16() {
        #expect(typed("s = \"é😀\"; |cube(1);") == "s = \"é😀\"; {|\n    cube(1);\n}")
    }

    @Test(arguments: [
        "|cube(1)",                  // a cut statement: no `;`
        "|union() { cube(1);",       // a cut block
        "a = |b + 1;",               // an expression
        "cube(|1);",                 // an argument
        "cube(1);\n|\nsphere(1);",   // a blank line
        "| cube(1);",                // a space before the statement
        "cu|be(1);",                 // inside a name
        "cube(1);|",                 // after the statement
        "// |cube(1);",              // in a comment
        "|",                         // an empty file
    ])
    func elsewhereItDoesntWrap(_ marked: String) {
        #expect(typed(marked) == nil)
    }
}
