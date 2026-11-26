import Foundation
import Testing
@testable import SCADEditor

/// The built-in functions, each answer as OpenSCAD 2026.10.31 echoed it.
@Suite("Built-in functions — OpenSCAD's answers")
struct BuiltinFunctionTests {

    @Test(arguments: mathCases)
    func math(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    /// Exact to the bit: each `==` here was true in OpenSCAD.
    @Test(arguments: trigonometryCases)
    func trigonometry(_ expression: String, _ expected: Double) {
        #expect(Evaluate.value(expression) == .number(expected))
    }

    @Test(arguments: listsCases)
    func lists(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test(arguments: textAndTypesCases)
    func textAndTypes(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test(arguments: searchCases)
    func search(_ expression: String, _ expected: String) {
        #expect(Evaluate.echoed(expression) == expected)
    }

    @Test func theUnsupportedOnesAreUndefWithAWarning() async {
        #expect(Evaluate.echoed("rands(0, 1, 1)") == "undef")
        #expect(await Evaluate.diagnostics("x = textmetrics(\"a\");")
                == ["1: SCADEditor doesn't evaluate textmetrics(); it is undef here"])
    }

    // MARK: Cases

    static let mathCases: [(String, String)] = [
        ("round(2.5)", "3"), ("round(-2.5)", "-3"), ("round(0.5)", "1"), ("floor(-1.5)", "-2"), ("ceil(-1.5)", "-1"),
        ("abs(-3)", "3"), ("abs(-0)", "0"), ("abs(\"a\")", "undef"), ("sign(-2)", "-1"), ("sign(0)", "0"),
        ("sign(0 / 0)", "0"), ("ln(1)", "0"), ("ln(-1)", "nan"), ("log(100)", "2"), ("log(2, 8)", "3"),
        ("log(10, 100)", "2"), ("log(0)", "-inf"), ("pow(2, 10)", "1024"), ("pow(0, 0)", "1"), ("sqrt(-1)", "nan"),
        ("sqrt([4])", "undef"), ("exp(1)", "2.71828"), ("exp(1000)", "inf"), ("floor(\"2\")", "undef"),
        ("ceil(true)", "undef"), ("atan2(0, -1)", "180"), ("tan(90)", "inf"), ("tan(270)", "-inf"),
        ("tan(-90)", "-inf"), ("acos(2)", "nan"), ("sin(1 / 0)", "nan"),
    ]

    static let trigonometryCases: [(String, Double)] = [
        ("sin(30)", 0.5), ("cos(60)", 0.5), ("cos(90)", 0), ("sin(180)", 0), ("tan(45)", 1), ("sin(390)", 0.5),
        ("sin(10)", 0.17364817766693033), ("sin(89.9)", 0.99999847691328769), ("sin(123.4)", 0.83484786326340643),
        ("sin(1000000)", -0.98480775301220802), ("cos(89.9)", 0.0017453283658982095), ("cos(33.3333)", 0.83548813110415954),
        ("tan(30)", 0.57735026918962573), ("tan(17)", 0.30573068145866039), ("tan(46)", 1.0355303137905694),
        ("tan(59)", 1.6642794823505183), ("tan(89)", 57.289961630759144), ("tan(-100)", 5.6712818196177075),
        ("asin(0.5)", 30), ("asin(-0.5)", -30), ("asin(sqrt(0.5))", 45), ("asin(sqrt(3) / 2)", 60),
        ("acos(-0.5)", 120), ("acos(sqrt(3) / 2)", 30), ("acos(-sqrt(0.5))", 135), ("asin(0.3)", 17.457603123722091),
        ("asin(1 / 3)", 19.471220634490692), ("acos(0.1)", 84.260829522733218), ("atan(0.2)", 11.309932474020215),
        ("atan2(1, 3)", 18.43494882292201), ("atan2(2, -5)", 158.19859051364818),
    ]

    static let listsCases: [(String, String)] = [
        ("min(3, 1, 2)", "1"), ("max([3, 1, 2])", "3"), ("min(2)", "2"), ("min([])", "undef"), ("max()", "undef"),
        ("min(1, [2])", "undef"), ("min([1, \"a\"])", "undef"), ("max([2, 5], [1])", "undef"), ("min(true)", "undef"),
        ("max(1, 2, \"3\")", "undef"), ("norm([3, 4])", "5"), ("norm([])", "0"), ("norm([1, \"a\"])", "undef"),
        ("norm(3)", "undef"), ("cross([1, 0, 0], [0, 1, 0])", "[0, 0, 1]"), ("cross([1, 0], [0, 1])", "1"),
        ("cross([1, 2, 3], [1, 2])", "undef"), ("len([1, 2])", "2"), ("len(\"ab\")", "2"), ("len(\"café😀\")", "5"),
        ("len(3)", "undef"), ("len(undef)", "undef"), ("len([0:3])", "undef"), ("len([[1], [2, 3]])", "2"),
        ("concat([1], [2, 3], 4, \"ab\")", "[1, 2, 3, 4, \"ab\"]"), ("concat()", "[]"),
        ("concat([1], [0:2])", "[1, [0 : 1 : 2]]"), ("concat(\"ab\", \"c\")", "[\"ab\", \"c\"]"),
        ("lookup(1.5, [[1, 10], [2, 20]])", "15"), ("lookup(0, [[1, 10], [2, 20]])", "10"),
        ("lookup(5, [[1, 10], [2, 20]])", "20"), ("lookup(3, [[1, 10], [5, 50], [2, 20]])", "30"),
        ("lookup(1.5, [[2, 20], [1, 10]])", "15"), ("lookup(1, [])", "undef"), ("lookup(1, [[1, 2, 3]])", "undef"),
        ("lookup(\"a\", [[1, 2]])", "undef"), ("lookup(1, [[1, 2], [3]])", "2"), ("lookup(1, [[1, 2], [3, \"a\"]])", "2"),
        ("abs(1, 2)", "undef"), ("is_num(1, 2)", "undef"), ("version_num(1)", "undef"), ("log(10)", "1"),
    ]

    static let textAndTypesCases: [(String, String)] = [
        ("chr(65, 66)", "\"AB\""), ("chr([65, 66])", "\"AB\""), ("chr(-1)", "\"\""), ("chr(0)", "\"\""),
        ("chr(\"a\")", "\"\""), ("chr(65.7)", "\"A\""), ("chr(1114112)", "\"\""), ("chr(55296)", "\"\""),
        ("chr([65, [66]])", "\"AB\""), ("chr(65, \"b\", 66)", "\"AB\""), ("chr(128512)", "\"😀\""),
        ("ord(\"ab\")", "97"), ("ord(\"\")", "undef"), ("ord(1)", "undef"), ("ord([65])", "undef"), ("ord(\"é\")", "233"),
        ("str()", "\"\""), ("str(\"a\", 1.5)", "\"a1.5\""), ("str([0:2], 1 / 3)", "\"[0 : 1 : 2]0.333333\""),
        ("str(true, undef)", "\"trueundef\""),
        ("version()", "[2026, 10, 31]"), ("version_num()", "2.0261e+7"), ("is_num(0 / 0)", "false"),
        ("is_num(1 / 0)", "true"), ("is_list([0:1])", "false"), ("is_function(function(x) x)", "true"),
        ("is_object(1)", "false"), ("is_bool(0)", "false"), ("is_list(\"a\")", "false"), ("is_string([])", "false"),
        ("is_undef(undef)", "true"), ("is_undef(0)", "false"), ("is_string(\"\")", "true"), ("is_bool(false)", "true"),
    ]

    static let searchCases: [(String, String)] = [
        ("search(\"a\", \"abcabc\")", "[0]"), ("search(\"a\", \"abcabc\", 0)", "[[0, 3]]"),
        ("search(\"a\", \"abcabc\", 2)", "[[0, 3]]"), ("search(\"ax\", \"abcabc\")", "[0]"),
        ("search(\"ax\", \"abcabc\", 0)", "[[0, 3], []]"), ("search(\"z\", \"abc\")", "[]"), ("search(\"\", \"abc\")", "[]"),
        ("search(3, [1, 3, 5, 3])", "[1]"), ("search(3, [1, 3, 5, 3], 0)", "[1, 3]"), ("search(9, [1, 3])", "[]"),
        ("search([3, 9], [1, 3, 5])", "[1, []]"), ("search([3, 9], [1, 3, 5, 3], 0)", "[[1, 3], []]"),
        ("search([[1, \"x\"]], [[1, \"x\"], [2, \"y\"]])", "[0]"), ("search([[1, \"x\"]], [[1, \"x\"], [2, \"y\"]], 0)", "[[0]]"),
        ("search([1], [[1, \"x\"], [2, \"y\"]])", "[0]"), ("search(2, [[1, \"a\"], [2, \"b\"]])", "[1]"),
        ("search(\"b\", [[\"a\", 1], [\"b\", 2]])", "[1]"), ("search(\"b\", [[\"a\", 1], [\"b\", 2]], 0, 0)", "[[1]]"),
        ("search(2, [[\"a\", 1], [\"b\", 2]], 1, 1)", "[1]"), ("search(\"ab\", [[\"a\", 1], [\"b\", 2], [\"a\", 3]], 0)", "[[0, 2], [1]]"),
        ("search(\"a\", [\"a\", \"b\", \"a\"])", "[]"), ("search([\"a\", \"b\"], [\"a\", \"b\", \"a\"], 0)", "[[0, 2], [1]]"),
        ("search(true, [true, false, true], 0)", "undef"), ("search(\"abc\", \"xbc\")", "[1, 2]"), ("search(3, \"a3\")", "[]"),
        ("search(undef, [undef, 1])", "undef"), ("search([1, 2], [[1, 2], 3])", "[0, []]"),
        ("search(\"ab\", \"ab ab\", 1, 0)", "[0, 1]"), ("search(1, [[0, 1], [1, 0]], 0, 1)", "[0]"),
        ("search(1, [[0, 1], [1, 0]], 0, 5)", "[]"), ("search(\"a\", [[\"xa\", 1]])", "[]"),
        ("search([[1, 2]], [[1, 2], [3]], 0)", "[[0]]"), ("search(1, [])", "[]"), ("search([], [1])", "[]"),
        ("search(1, [[1]], -1)", "[0]"),
    ]
}
