import Foundation
import Testing
@testable import SCADEditor

/// Statements spanning lines fold from the tree: every line after the
/// first, the last included unless other code follows it there; kept and
/// moved through edits that miss them until the next analysis.
@Suite("Folding — statements spanning lines")
struct FoldStatementTests {

    private func analysed(_ text: String) -> LiveTokens {
        LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text))
    }

    private func spans(_ text: String) -> [FoldSpan] {
        let tokens = analysed(text)
        return FoldSpans.spans(tokens: tokens, pairs: tokens.pairs ?? BracketPairs(counting: tokens.tokens))
    }

    private func hidden(_ text: String) -> [String] {
        spans(text).map { (text as NSString).substring(with: $0.hidden) }
    }

    @Test func aFunctionsExpressionFoldsUnderItsFirstLine() {
        #expect(hidden("function f(x) =\n  x + 1;\ncube(1);\n") == ["  x + 1;\n"])
        #expect(spans("function f(x) =\n  x + 1;\n").map(\.lineCount) == [1])
    }

    @Test(arguments: [
        ("a = 1 +\n  2 +\n  3;\n", "  2 +\n  3;\n"),                    // an assignment
        ("translate([1, 0, 0])\n  cube(1);\n", "  cube(1);\n"),          // a call without braces
        ("module m()\n  cube(1);\n", "  cube(1);\n"),                    // a definition without braces
        ("a = 1 +\n  2; // two\n", "  2; // two\n"),                     // a comment after it hides with it
    ])
    func everyKindOfStatementFolds(_ text: String, _ hides: String) {
        #expect(hidden(text) == [hides])
    }

    @Test func codeAfterItOnItsLastLineStaysShown() {
        #expect(spans("a = 1 +\n  2; b = 3;\n").isEmpty)                  // only its last line to hide
        #expect(hidden("a = 1 +\n  2 +\n  3; b = 3;\n") == ["  2 +\n"])
    }

    @Test(arguments: ["a = 1;\n", "cube(1);\nsphere(2);\n", ""])
    func aStatementOnOneLineDoesntFold(_ text: String) {
        #expect(spans(text).isEmpty)
    }

    @Test func withBracketsOneSpanPerLineTheLargest() {
        let text = "if (a) {\n  x();\n} else {\n  y();\n}\n"
        let first = spans(text).first
        #expect(first?.openingLineStart == 0)
        #expect(first.map { (text as NSString).substring(with: $0.hidden) } == "  x();\n} else {\n  y();\n}\n")
    }

    @Test func statementsMoveWithEditsThatMissThemAndGoWithOnesThatTouch() {
        let text = "a = 1;\nb = 2 +\n  3;\nc = 4;\n"
        let tokens = analysed(text)
        #expect(tokens.statements.count == 1)
        let before = tokens.updated(to: SourceText("aa = 1;\nb = 2 +\n  3;\nc = 4;\n"))      // typed before it
        #expect(before.statements.first?.start.utf8 == tokens.statements[0].start.utf8 + 1)
        let after = tokens.updated(to: SourceText("a = 1;\nb = 2 +\n  3;\nc = 44;\n"))       // after it
        #expect(after.statements == tokens.statements)
        let inside = tokens.updated(to: SourceText("a = 1;\nb = 2 +\n  33;\nc = 4;\n"))      // inside it
        #expect(inside.statements.isEmpty)
        #expect(LiveTokens(SourceText(text)).statements.isEmpty)                             // none before an analysis
    }

    @Test(.enabled(if: PinnedLibrary.allFetched, "the pinned libraries aren't fetched"))
    func gearsFunctionsWithoutBracketsFold() throws {
        let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
        let found = spans(text)
        for name in ["function _working_normal_pressure_angle_skew(", "function _gear_skew_inputs("] {
            let line = (text as NSString).range(of: name).location
            #expect(found.contains { $0.openingLineStart == line }, "\(name)")
        }
    }
}
