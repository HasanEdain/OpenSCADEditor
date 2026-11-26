import Foundation
import Testing
@testable import SCADEditor

/// Coloring, bracket pairs and fold regions, read from one parse.
@Suite("Editor analysis — coloring, pairs and folds from the parse tree")
struct EditorAnalysisTests {

    /// Each span as `text:style`, in order.
    private func styles(_ text: String) -> [String] {
        let analysis = DocumentAnalysis(text)
        return analysis.highlights.spans.map { "\(analysis.source.string(in: $0.range)):\($0.style)" }
    }

    @Test func colorsByWhatTheParserAndResolverSay() {
        #expect(styles("x = 1; // note") == ["1:number", "// note:comment"])
        #expect(styles("s = \"a\";") == ["\"a\":string"])
        #expect(styles("module box() cube(1);\nbox();") == ["module:keyword", "box:module", "cube:builtin", "1:number", "box:module"])
        #expect(styles("function f(x) = sin(x);\ny = f(2);")
                == ["function:keyword", "f:function", "sin:builtin", "f:function", "2:number"])
        #expect(styles("$fn = 3;") == ["$fn:specialVariable", "3:number"])
        #expect(styles("use <lib.scad>") == ["use:keyword", "<lib.scad>:string"])
        #expect(styles("x = 1 @ 2;") == ["1:number", "@:error", "2:number"])
        // A name that is only a variable, or unknown, isn't colored.
        #expect(styles("w = 2;\nnope();\ncube(w);") == ["2:number", "cube:builtin"])
    }

    @Test func findsTheSpansOverAStretch() throws {
        let analysis = DocumentAnalysis("a = 1;\nb = 22;\nc = 333;")
        let source = analysis.source
        let line2 = try #require(source.lineRange(2))
        #expect(analysis.highlights.spans(overlapping: line2).map { source.string(in: $0.range) } == ["22"])
        #expect(analysis.highlights.spans(overlapping: SourceRange(emptyAt: source.end)).isEmpty)
    }

    @Test func pairsBracketsTheParserPaired() {
        let text = "x = [1, (2)];\nmodule m() { s = \"(\"; }"
        let analysis = DocumentAnalysis(text)
        let source = analysis.source
        func partner(_ utf8: Int) -> String? {
            analysis.pairs.partner(of: SourceOffset(utf8: utf8)).map { "\(source.position(of: $0.start).map { "\($0.line):\($0.column)" } ?? "")" }
        }
        #expect(partner(4) == "1:12")   // [ … ]
        #expect(partner(8) == "1:11")   // ( … )
        #expect(partner(11) == "1:5")   // ] back to [
        #expect(partner(25) == "2:23")  // { … }, past the "(" in the string
        #expect(analysis.pairs.pairs.count == 4)
        #expect(DocumentAnalysis("x = (1;").pairs.pairs.isEmpty)
    }

    @Test func theCaretPairIsTheBracketAfterItElseBefore() {
        let analysis = DocumentAnalysis("f([1]);")
        let source = analysis.source
        func caret(_ utf8: Int) -> [Int]? {
            analysis.pairs.pair(atCaret: SourceOffset(utf8: utf8), in: source).map { [$0.0.start.utf8, $0.1.start.utf8] }
        }
        #expect(caret(1) == [1, 5])
        #expect(caret(2) == [2, 4])
        #expect(caret(6) == [5, 1])
        #expect(caret(0) == nil)
    }

    @Test func foldsEveryBracketSpanningLines() {
        let text = "module m() {\n  cube(1);\n  sphere(1);\n}\nv = [\n  1,\n  2\n];\nshort = [1,\n2];"
        let folds = DocumentAnalysis(text).folds
        #expect(folds == [FoldRegion(openingLine: 1, hiddenLines: 2 ... 3), FoldRegion(openingLine: 5, hiddenLines: 6 ... 7)])
        #expect(DocumentAnalysis("").folds.isEmpty)
        // A region nested on the same opening line folds as the outer one.
        #expect(DocumentAnalysis("a = [[\n1,\n2]];").folds == [FoldRegion(openingLine: 1, hiddenLines: 2 ... 2)])
    }
}
