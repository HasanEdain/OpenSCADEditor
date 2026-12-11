import Foundation
import Testing
@testable import SCADEditor

/// Failed asserts and other errors that stop evaluation, each as OpenSCAD
/// 2026.10.31 reported it: its message, quoting the condition as OpenSCAD
/// writes it back, and its line.
@Suite("Asserts — OpenSCAD's message, on the assert's line")
struct AssertTests {

    @Test func aPassingAssertSaysNothing() async {
        #expect(await Evaluate.diagnostics("x = 2;\nassert(x == 2);").isEmpty)
    }

    @Test func aFailingAssertQuotesItsCondition() async {
        #expect(await Evaluate.diagnostics("assert(1 == 2);") == ["1: Assertion '(1 == 2)' failed"])
        #expect(await Evaluate.diagnostics("assert(false, \"my message\");")
                == ["1: Assertion 'false' failed: \"my message\""])
        #expect(await Evaluate.diagnostics("assert(1 == 2, 42);") == ["1: Assertion '(1 == 2)' failed: 42"])
    }

    @Test func theLineIsTheAssertKeywordsAndTheFirstFailureStops() async {
        #expect(await Evaluate.diagnostics("x = 1;\nassert(\n  x == 2,\n  \"m\");\nassert(false);")
                == ["2: Assertion '(x == 2)' failed: \"m\""])
    }

    @Test func itsArgumentsAreBoundAsAnyModulesAre() async {
        #expect(await Evaluate.diagnostics("assert(condition = false, \"m\");")
                == ["1: Assertion 'false' failed: \"m\""])
        #expect(await Evaluate.diagnostics("assert(message = \"m\", condition = false);")
                == ["1: Assertion 'false' failed: \"m\""])
        #expect(await Evaluate.diagnostics("x = assert(true, \"m\", 3) 1;")
                == ["1: Too many unnamed arguments supplied"])
    }

    @Test func aPassingAssertStillEvaluatesItsMessage() async {
        let tree = Parser.parse(SourceText("assert(true, echo(\"m\") \"x\");\nx = assert(true, echo(\"e\") 1) 2;\n"))
        let evaluation = await Evaluation.run(tree)
        #expect(evaluation.echoes.map(\.text) == ["\"e\"", "\"m\""])
    }

    @Test func anAssertInAFunctionFailsWhereItIsWritten() async {
        #expect(await Evaluate.diagnostics("function f(x) = assert(x > 0) x;\ny = f(-1);")
                == ["1: Assertion '(x > 0)' failed"])
    }

    @Test func aFileWithASyntaxErrorIsntEvaluated() async {
        #expect(await Evaluate.diagnostics("assert(false);\nx = ;").isEmpty)
    }

    @Test(arguments: writesTheConditionBackAsOpenSCADDoesCases)
    func writesTheConditionBackAsOpenSCADDoes(_ expression: String, _ printed: String) async {
        let prelude = "a=false;b=0;c=0;v=[1];f=function() 1;g=f;\n"
        #expect(await Evaluate.errors(prelude + "assert((\(expression)) && false);")
                == ["2: Assertion '(\(printed) && false)' failed"])
    }

    @Test func recursionPastTheLimitIsAnErrorAtTheCall() async {
        #expect(await Evaluate.diagnostics("function f(n) = f(n + 1);\nx = f(0);")
                == ["1: Recursion detected calling function 'f'"])
        #expect(await Evaluate.diagnostics("function f(n) =\n  n == 0 ? 0 :\n  1 + f(n - 1);\nx = f(100000);")
                == ["3: Recursion detected calling function 'f'"])
    }

    @Test func recursionWithinTheLimitRuns() async {
        let depth = Evaluator.maximumCallDepth - 1
        #expect(await Evaluate.diagnostics("function f(n) = n == 0 ? 0 : 1 + f(n - 1);\nassert(f(\(depth)) == \(depth));")
                .isEmpty)
    }

    @Test func tailRecursionRunsPastTheDepthLimitToItsOwn() async {
        let calls = Evaluator.maximumTailCalls
        let countdown = "function f(n) = n == 0 ? 0 : f(n - 1);\n"
        #expect(await Evaluate.diagnostics(countdown + "assert(f(\(calls - 1)) == 0);").isEmpty)
        #expect(await Evaluate.diagnostics(countdown + "x = f(\(calls));")
                == ["1: Recursion detected calling function 'f'"])
        #expect(await Evaluate.diagnostics("function f(n) = let(m = n - 1) n == 0 ? 0 : (f(m));\nassert(f(100000) == 0);")
                .isEmpty)
    }

    @Test func aCStyleForStopsAfterItsLimit() async {
        let limit = Evaluator.maximumLoopCount
        #expect(await Evaluate.diagnostics("x = [for (i = 0; i < \(limit); i = i + 1) 0];\nassert(len(x) == \(limit));")
                .isEmpty)
        #expect(await Evaluate.diagnostics("x = [for (i = 0; true; i = i + 1) i];")
                == ["1: For loop counter exceeded limit"])
    }

    // MARK: Cases

    static let writesTheConditionBackAsOpenSCADDoesCases: [(String, String)] = [
        ("a", "a"), ("1 + 2 * 3", "(1 + (2 * 3))"), ("(1 + 2) * 3", "((1 + 2) * 3)"), ("-a", "-a"),
        ("!a", "!a"), ("- -a", "--a"), ("+a", "a"), ("~a", "~a"), ("(a)", "a"), ("2 ^ 3 ^ 2", "(2 ^ (3 ^ 2))"),
        ("-2 ^ 2", "-(2 ^ 2)"), ("a ? b : c", "(a ? b : c)"), ("[1, [2, 3]]", "[1, [2, 3]]"), ("[]", "[]"),
        ("\"s\\\"q\"", "\"s\\\"q\""), ("\"a\\nb\\tc\\\\d\"", "\"a\\nb\\tc\\\\d\""), ("\"\\r\"", "\"\\r\""),
        ("f(1, x = 2)", "f(1, x = 2)"), ("f()", "f()"), ("v[1][0]", "v[1][0]"), ("v.x", "v.x"),
        ("f(g(1))[0].x", "f(g(1))[0].x"), ("[0:3]", "[0 : 3]"), ("[0:2:6]", "[0 : 2 : 6]"),
        ("let(a = 1, b = 2) a + b", "let(a = 1, b = 2) (a + b)"), ("function(x, y = 2) x", "function(x, y = 2) x"),
        ("assert(true) 1", "assert(true) 1"), ("echo(1) 2", "echo(1) 2"), ("assert(true)", "assert(true)"),
        ("1.5e10", "1.5e+10"), ("12345678", "1.23457e+7"), ("1/3", "(1 / 3)"), ("0x10", "16"), ("undef", "undef"),
        ("true && false || true", "((true && false) || true)"), ("7 & 3 | 1 << 2", "((7 & 3) | (1 << 2))"),
        ("[for (i = [0:3]) i]", "[for(i = [0 : 3]) (i)]"),
        ("[for (i = [0:3]) if (i < 2) i else 0]", "[for(i = [0 : 3]) (if((i < 2)) (i) else (0))]"),
        ("[for (i = [0:3]) if (i < 2) i]", "[for(i = [0 : 3]) (if((i < 2)) (i))]"),
        ("[for (i = [0:3]) let(j = i) j]", "[for(i = [0 : 3]) (let(j = i) j)]"),
        ("[each [1, 2], 3]", "[each ([1, 2]), 3]"),
        ("[for (i = 0; i < 4; i = i + 1) i]", "[for(i = 0;(i < 4);i = (i + 1)) i]"),
        ("[for (i = [0:1], j = [0:1]) i]", "[for(i = [0 : 1], j = [0 : 1]) (i)]"),
        ("[for (i = [0:1]) for (j = [0:1]) [i, j]]", "[for(i = [0 : 1]) (for(j = [0 : 1]) ([i, j]))]"),
        ("[(for (i = [0:1]) i)]", "[for(i = [0 : 1]) (i)]"), ("[if (true) 1]", "[if(true) (1)]"),
        ("[let(a = 1) a]", "[let(a = 1) a]"), ("\"é😀\"", "\"é😀\""),
    ]
}
