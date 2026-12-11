import Foundation
import Testing
@testable import SCADEditor

/// A built-in function takes its named arguments by position, in the order
/// written, the names ignored, as OpenSCAD 2026.10.31 does (checked by
/// running it).
struct BuiltinNamedArgumentTests {

    /// What `echo(<expression>)` prints, and its warnings' messages.
    private static func echo(_ expression: String) async -> (echo: String?, warnings: [String]) {
        let evaluation = await Evaluation.run(Parser.parse(SourceText("echo(\(expression));\n")))
        return (evaluation.echoes.first?.text, evaluation.diagnostics.map(\.message))
    }

    @Test(arguments: [
        ("abs(x=-2)", "2"),
        ("len(v=[1,2])", "2"),
        ("max(1, x=5)", "5"),
        ("min(v=[3,1])", "1"),
        ("norm(v=[3,4])", "5"),
        ("atan2(y=1, x=2)", "26.5651"),
        // The name is ignored: only the order counts.
        ("atan2(x=2, y=1)", "63.4349"),
        ("log(x=8, b=2)", "0.333333"),
        ("pow(exp=3, base=2)", "9"),
        ("pow(exp=3, 2)", "9"),
        ("concat(b=[2], [1])", "[2, 1]"),
        ("str(b=1, \"a\")", "\"1a\""),
        ("lookup(key=1.5, table=[[1,10],[2,20]])", "15"),
        ("search(\"a\", \"abca\", num_returns_per_match=0)", "[[0, 3]]"),
        ("chr(x=65)", "\"A\""),
        ("is_object(x=1)", "false"),
        ("version(x=1)", "[2026, 10, 31]"),
        ("version_num(x=1)", "undef"),
    ])
    func aNamedArgumentCountsByItsPlace(_ expression: String, _ echoed: String) async {
        let result = await Self.echo(expression)
        #expect(result.echo == echoed)
        #expect(result.warnings.isEmpty)
    }

    @Test(arguments: [
        ("sin(1, y=2)", "sin() number of parameters does not match: expected 1, found 2"),
        ("abs(x=-1, y=2)", "abs() number of parameters does not match: expected 1, found 2"),
        ("len(v=[1], w=2)", "len() number of parameters does not match: expected 1, found 2"),
    ])
    func aNamedArgumentCountsTowardTheNumber(_ expression: String, _ warning: String) async {
        let result = await Self.echo(expression)
        #expect(result.echo == "undef")
        #expect(result.warnings == [warning])
    }

    @Test func parentModuleTakesANamedIndex() async {
        let text = "module m() echo(parent_module(n=0));\nm();\n"
        let evaluation = await Evaluation.run(Parser.parse(SourceText(text)))
        #expect(evaluation.echoes.map(\.text) == ["\"m\""])
    }
}
