import Foundation
import Testing
@testable import SCADEditor

/// Operators and expressions, each answer as OpenSCAD 2026.10.31 echoed it.
@Suite("Operators — OpenSCAD's values, undef where it has none")
struct OperatorTests {

    @Test(arguments: arithmeticCases)
    func arithmetic(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test(arguments: comparisonsAndTruthCases)
    func comparisonsAndTruth(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test(arguments: indexingCases)
    func indexing(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test(arguments: rangesAndComprehensionsCases)
    func rangesAndComprehensions(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test func namesFollowScopeResolution() {
        #expect(Evaluate.echoed("x", after: "x = 1;\ny = 2;\nx = 3;") == "3")
        #expect(Evaluate.echoed("a", after: "a = b;\nb = 2;") == "undef")
        #expect(Evaluate.echoed("a", after: "b = 1;\na = b;\nb = 2;") == "2")
        #expect(Evaluate.echoed("[f, f(0)]", after: "f = 3;\nfunction f(x) = 10;") == "[3, 10]")
        #expect(Evaluate.echoed("f(0)", after: "function f(x) = 1;\nf = function(x) 2;") == "1")
        #expect(Evaluate.echoed("len([1, 2])", after: "len = 5;") == "2")
        #expect(Evaluate.echoed("g(4)", after: "g = function(x) x * 2;") == "8")
        #expect(Evaluate.echoed("f()", after: "a = 1;\nf = function() a;\na = 2;") == "2")
        #expect(Evaluate.echoed("let(i = 3) [for (i = [0:1]) let(i = i + 5) i]") == "[5, 6]")
    }

    /// `assert` and `echo` may end without a body, as `undef`; `let` can't.
    @Test func assertAndEchoMayHaveNoBody() {
        #expect(Evaluate.echoed("assert(true)") == "undef")
        #expect(Evaluate.echoed("[echo(1), 2]") == "[undef, 2]")
        #expect(Evaluate.echoed("(echo(1))") == "undef")
        #expect(Evaluate.echoed("assert(true) + 1") == "1")
        // As BOSL2 writes them: a bodiless `echo` or `assert` before a conditional's `:`.
        #expect(Evaluate.echoed("true ? echo(\"e\") : 2") == "undef")
        #expect(Evaluate.echoed("false ? 1 : assert(true)") == "undef")
        #expect(Evaluate.echoed("[true ? echo(\"a\") : 0]") == "[undef]")
        #expect(Parser.parse(SourceText("d = v ? echo(\"x\") : 0;")).diagnostics.isEmpty)
        #expect(!Parser.parse(SourceText("x = let(a = 1);")).diagnostics.isEmpty)
        #expect(!Parser.parse(SourceText("x = assert(true) ? 1 : 2;")).diagnostics.isEmpty)
    }

    @Test func callsBindArgumentsAsOpenSCADDoes() {
        let area = "function area(width, depth = 2) = width * depth;"
        #expect(Evaluate.echoed("area(3)", after: area) == "6")
        #expect(Evaluate.echoed("area(depth = 4, width = 3)", after: area) == "12")
        #expect(Evaluate.echoed("area()", after: area) == "undef")
        #expect(Evaluate.echoed("f(1)", after: "k = 9;\nfunction f(a, b = k) = [a, b];") == "[1, 9]")
        #expect(Evaluate.echoed("f(5)", after: "function f(n) = n <= 1 ? 1 : n * f(n - 1);") == "120")
        #expect(Evaluate.echoed("f($fn = 7)", after: "function f() = $fn;") == "7")
        #expect(Evaluate.echoed("f()", after: "$fn = 20;\nfunction f() = $fn;") == "20")
        #expect(Evaluate.echoed("notDefined(1)") == "undef")
    }

    @Test func specialVariablesHaveOpenSCADsDefaults() {
        #expect(Evaluate.echoed("[$fn, $fa, $fs, $t, $preview, $vpr, $vpt, $vpd, $vpf]")
                == "[0, 12, 2, 0, true, [55, 0, 25], [0, 0, 0], 140, 22.5]")
        #expect(Evaluate.echoed("[$children, $parent_modules, $size]") == "[undef, undef, undef]")
    }

    // MARK: Cases

    static let arithmeticCases: [(String, String)] = [
        ("[1, 2] + [3]", "[4]"), ("[1, 2] * 2", "[2, 4]"), ("2 * [1, 2]", "[2, 4]"), ("[1, 2] * [3, 4]", "11"),
        ("[[1, 2], [3, 4]] * [1, 1]", "[3, 7]"), ("[1, 1] * [[1, 2], [3, 4]]", "[4, 6]"),
        ("[[1, 2], [3, 4]] * [[1, 0], [0, 1]]", "[[1, 2], [3, 4]]"), ("[1, 2] * [1, 2, 3]", "undef"),
        ("\"a\" + \"b\"", "undef"), ("undef + 1", "undef"), ("true + 1", "undef"), ("-[1, 2]", "[-1, -2]"),
        ("[4, 6] / 2", "[2, 3]"), ("2 / [1, 2]", "[2, 1]"), ("[1, 2] - [1]", "[0]"), ("[1, 2] % 2", "undef"),
        ("[1, 2] + [[1], 3]", "[undef, 5]"), ("[[1, 2]] + [[3, 4]]", "[[4, 6]]"), ("-\"a\"", "undef"),
        ("-[1, \"a\"]", "[-1, undef]"), ("\"ab\" * 2", "undef"),
        ("5 % 3", "2"), ("-5 % 3", "-2"), ("5.5 % 2", "1.5"), ("2 ^ 10", "1024"), ("(-8) ^ (1 / 3)", "nan"),
        ("1 / 0", "inf"), ("-1 / 0", "-inf"), ("0 / 0", "nan"),
        ("7 & 3", "3"), ("6 | 1", "7"), ("1 << 3", "8"), ("16 >> 2", "4"), ("~5", "-6"), ("7.5 & 3", "3"),
        ("-1 & 255", "255"),
    ]

    static let comparisonsAndTruthCases: [(String, String)] = [
        ("[1, 2] == [1, 2]", "true"), ("\"a\" < \"b\"", "true"), ("[1] < [2]", "true"), ("1 < \"a\"", "undef"),
        ("1 == true", "false"), ("\"1\" == 1", "false"), ("undef == undef", "true"), ("[1, [2]] == [1, [2]]", "true"),
        ("[1, 2] < [1, 3]", "true"), ("[1] < [1, 2]", "true"), ("[2] < [1, 5]", "false"), ("\"b\" > \"abc\"", "true"),
        ("true < 2", "undef"), ("undef < 1", "undef"), ("[1, 2] <= [1, 2]", "true"), ("1 == 1.0", "true"),
        ("[1, 2] == [1, 2.0]", "true"), ("1 / 0 == 1 / 0", "true"), ("0 / 0 == 0 / 0", "false"), ("true > false", "true"),
        ("[0:3] == [0:1:3]", "true"), ("[1, \"a\"] < [1, \"b\"]", "true"),
        ("!undef", "true"), ("!\"\"", "true"), ("![]", "true"), ("!0", "true"), ("!\"a\"", "false"),
        ("true && 1", "true"), ("0 || \"\"", "false"), ("undef ? 1 : 2", "2"), ("[] ? 1 : 2", "2"),
        ("(0 / 0) ? 1 : 2", "1"), ("[0:1] ? 1 : 2", "1"), ("\" \" ? 1 : 2", "1"), ("[0] ? 1 : 2", "1"),
    ]

    static let indexingCases: [(String, String)] = [
        ("[1, 2, 3][1.5]", "2"), ("[1, 2, 3][0.5]", "1"), ("[1, 2, 3][-0.5]", "1"), ("[1, 2][true]", "undef"),
        ("[\"a\", \"b\"][5]", "undef"), ("\"abc\"[1]", "\"b\""), ("\"abc\"[-1]", "undef"), ("[1, 2, 3].y", "2"),
        ("[1, 2].z", "undef"), ("\"abc\".x", "undef"), ("[0:3][1]", "1"), ("[1:2:5][0]", "1"), ("[1:2:5][1]", "2"), ("[1:2:5][2]", "5"), ("[1:2:5][3]", "undef"), ("[0:3][2]", "3"), ("\"é😀\"[1]", "\"😀\""),
    ]

    static let rangesAndComprehensionsCases: [(String, String)] = [
        ("[for (i = [5:0]) i]", "[]"), ("[for (i = [0:0:3]) i]", "[]"), ("[for (i = [0:0.5:2]) i]", "[0, 0.5, 1, 1.5, 2]"),
        ("[for (i = [0:-1:3]) i]", "[]"), ("[for (i = [0.5:2]) i]", "[0.5, 1.5]"), ("len([for (i = [0:0.1:1]) i])", "11"),
        ("[for (i = [0:0.1:0.3]) i]", "[0, 0.1, 0.2, 0.3]"), ("len([for (i = [0:1:1 - 1e-15]) i])", "1"),
        ("[for (c = \"abc\") c]", "[\"a\", \"b\", \"c\"]"), ("[for (n = 5) n]", "[5]"), ("[for (u = undef) u]", "[]"),
        ("[each \"ab\"]", "[\"a\", \"b\"]"), ("[each [0:2]]", "[0, 1, 2]"), ("[each 5]", "[5]"),
        ("[for (i = [0:1]) for (j = [0:1]) [i, j]]", "[[0, 0], [0, 1], [1, 0], [1, 1]]"),
        ("[for (i = [0:2]) if (i > 0) i]", "[1, 2]"), ("[for (i = [0:3]) if (i < 2) \"a\" else \"b\"]", "[\"a\", \"a\", \"b\", \"b\"]"),
        ("[for (i = 0, j = 0; i < 3; i = i + 1, j = j + i) [i, j]]", "[[0, 0], [1, 1], [2, 3]]"),
        ("[for (i = [1:3]) let(sq = i * i) sq + 1]", "[2, 5, 10]"), ("[for (i = [0:1], j = [0:i]) [i, j]]", "[[0, 0], [1, 0], [1, 1]]"),
        ("let(a = 2, b = a + 1) a * b", "6"), ("[(for (i = [0:1]) i)]", "[0, 1]"),
    ]
}
