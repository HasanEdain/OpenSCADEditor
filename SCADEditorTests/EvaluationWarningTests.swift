import Foundation
import Testing
@testable import SCADEditor

/// The warnings evaluation gives, each as OpenSCAD 2026.10.31 printed it
/// for `x = <expression>;`: its message and line.
@Suite("Evaluation warnings — OpenSCAD's words, on its lines")
struct EvaluationWarningTests {

    private func warnings(_ expression: String) async -> [String] {
        let linePrefix = "1: "
        return await Evaluate.diagnostics("x = \(expression);").map {
            $0.hasPrefix(linePrefix) ? String($0.dropFirst(linePrefix.count)) : $0
        }
    }

    @Test(arguments: operatorCases)
    func operators(_ expression: String, _ expected: [String]) async {
        #expect(await warnings(expression) == expected)
    }

    @Test(arguments: builtinCases)
    func builtinFunctions(_ expression: String, _ expected: [String]) async {
        #expect(await warnings(expression) == expected)
    }

    @Test func rangesWarnWhenMadeAndWhenTooLongToStepThrough() async {
        #expect(await warnings("[5:0]") == ["begin is greater than the end, but step is positive"])
        #expect(await warnings("[0:-1:3]") == ["begin is smaller than the end, but step is negative"])
        #expect(await warnings("[0:0:1]").isEmpty)
        let tooMany = "Bad range parameter in for statement: too many elements (4294967295)"
        #expect(await warnings("[for (i = [0:0:1]) i]") == [tooMany])
        #expect(await warnings("[each [0:0:1]]") == [tooMany])
        #expect(await Evaluate.diagnostics("for (i = [0:0:1]) echo(i);") == ["1: " + tooMany])
    }

    @Test func callsWarnAboutArgumentsThatSetNothingOrSetTwice() async {
        let f = "function f(x) = x;\n"
        #expect(await Evaluate.diagnostics(f + "a = f(1, 2);") == ["2: Too many unnamed arguments supplied"])
        #expect(await Evaluate.diagnostics(f + "b = f(y = 1);") == ["2: variable \"y\" not specified as parameter"])
        #expect(await Evaluate.diagnostics(f + "c = f(1, x = 2);") == ["2: argument \"x\" overrides positional argument"])
        #expect(await Evaluate.diagnostics(f + "d = f(1, $fn = 3);").isEmpty)
        #expect(await Evaluate.diagnostics("module m(x) echo(x);\nm(1, 2);") == ["2: Too many unnamed arguments supplied"])
        #expect(await Evaluate.diagnostics("g = function(x) x;\nb = g(y = 3);")
                == ["2: variable \"y\" not specified as parameter"])
    }

    @Test func callingWhatIsntAFunctionWarns() async {
        #expect(await Evaluate.diagnostics("x = 5;\ny = x(1);") == ["2: Ignoring unknown function 'x'"])
        #expect(await warnings("undef(1)") == ["Can't call function on undefined"])
    }

    @Test func childrenAndParentModuleIndicesWarn() async {
        let m = "module m() { children(1); children(5); children(\"a\"); }\nm() { echo(\"a\"); echo(\"b\"); echo(\"c\"); }"
        #expect(await Evaluate.diagnostics(m) == [
            "1: Children index (5) out of bounds (3 children)",
            "1: Bad parameter type (\"a\") for children, only accept: empty, number, vector, range",
        ])
        #expect(await Evaluate.diagnostics("module m() { children(-1); }\nm() echo(1);")
                == ["1: Children index (-1) out of bounds (1 children)"])
        #expect(await warnings("parent_module(-1)") == ["Negative parent module index (-1) not allowed"])
        #expect(await warnings("parent_module(0)") == ["Parent module index (0) greater than the number of modules on the stack"])
        // With no index it is 1, the caller: a module called from the top has none.
        #expect(await warnings("parent_module()") == ["Parent module index (1) greater than the number of modules on the stack"])
        #expect(await warnings("parent_module(\"a\")")
                == ["parent_module() parameter could not be converted: argument 0: expected number, found string (\"a\")"])
        #expect(await warnings("parent_module(1, 2)")
                == ["parent_module() number of parameters does not match: expected 1, found 2"])
    }

    @Test func aWarningIsOnTheLineItsExpressionStarts() async {
        #expect(await Evaluate.diagnostics("x = 1 +\n  \"a\";") == ["1: undefined operation (number + string)"])
        #expect(await Evaluate.diagnostics("w = 0;\ny = [1,\n  2] *\n  [1];")
                == ["2: vector*vector requires matching lengths (2 != 1)"])
    }

    /// Found as the file is read, so in code that never runs too.
    @Test func undefinedEscapesAreFoundInAllCode() {
        let tree = Parser.parse(SourceText("function f() = \"\\q|\\a|\\x7F|\\x80|\\x00|\\u0000|\\U10FFFF|\\r|\\'\";\nx = \"\\x4|\\u12|\";"))
        #expect(tree.escapeWarnings.map { "\($0.line): \($0.message)" }
                == Array(repeating: "1: Undefined escape sequence", count: 4) + Array(repeating: "2: Undefined escape sequence", count: 2))
        #expect(Parser.parse(SourceText("x = \"\\n\\t\\\\\\\"é\";")).escapeWarnings.isEmpty)
    }

    // MARK: Cases

    static let operatorCases: [(String, [String])] = [
        ("\"a\" - 1", ["undefined operation (string - number)"]), ("[1] * \"a\"", ["undefined operation (vector * string)"]),
        ("true / 2", ["undefined operation (bool / number)"]), ("undef % 1", ["undefined operation (undefined % number)"]),
        ("2 ^ \"a\"", ["undefined operation (number ^ string)"]), ("[1] ^ 2", ["undefined operation (vector ^ number)"]),
        ("1 & \"a\"", ["undefined operation (number & string)"]), ("[1] | 1", ["undefined operation (vector | number)"]),
        ("1 << true", ["undefined operation (number << bool)"]), ("~\"a\"", ["undefined operation (~string)"]),
        ("~[1]", ["undefined operation (~vector)"]), ("-true", ["undefined operation (-bool)"]),
        ("-undef", ["undefined operation (-undefined)"]), ("+\"a\"", []), ("!\"a\"", []), ("\"a\" == 1", []),
        ("\"a\" < [1]", ["undefined operation (string < vector)"]), ("true >= 1", ["undefined operation (bool >= number)"]),
        ("undef > undef", ["operation undefined (undefined > undefined)"]),
        ("undef < undef", ["operation undefined (undefined < undefined)"]),
        ("\"a\" > undef", ["undefined operation (string > undefined)"]), ("[1] <= 1", ["undefined operation (vector <= number)"]),
        ("[1, 2] / [1]", ["undefined operation (vector / vector)"]), ("1 && \"a\"", []), ("5[0]", []), ("[1, 2][5]", []),
        ("(5).x", []), ("[1, 2, 3] + [1, \"a\"]", []), ("-[1, \"a\"]", []), ("[for (i = [0:0]) \"a\" + 1]", ["undefined operation (string + number)"]),
        ("[1, 2] * [1, 2, 3]", ["vector*vector requires matching lengths (2 != 3)"]),
        ("[1, \"a\"] * [1, 2]", ["undefined operation (string * number)"]),
        ("[1, [2]] * [1, 2]", ["undefined operation (vector * number)"]),
        ("[[1, 2], [3]] * [1, 1]", ["Matrix must be rectangular. Problem at row 1"]),
        ("[[1, 2], [3, 4]] * [1]", ["matrix*vector requires matrix column count to match vector length (2 != 1)"]),
        ("[[1, 2], [3, 4]] * [1, \"a\"]", ["Vector must contain only numbers. Problem at index 1"]),
        ("[[1, \"a\"], [3, 4]] * [1, 1]", ["Matrix must contain only numbers. Problem at row 0, col 1"]),
        ("[[1], 2] * [1, 2]", ["matrix*vector requires matrix column count to match vector length (1 != 2)"]),
        ("[[1, 2], 3] * [1, 2]", ["Matrix must be rectangular. Problem at row 1"]),
        ("[1, 2] * [[1], [2, 3]]", Array(repeating: "Matrix must be rectangular. Problem at row 1", count: 2)),
        ("[1, 2] * [[1, 2], [3, 4], [5, 6]]", ["vector*matrix requires vector length to match matrix row count (2 != 3)"]),
        ("[1, \"a\"] * [[1, 2], [3, 4]]", Array(repeating: "Vector must contain only numbers. Problem at index 1", count: 2)),
        ("[1, 2] * [[1, \"a\"], [3, 4]]", Array(repeating: "Matrix must contain only numbers. Problem at row 0, col 1", count: 2)),
        ("[[1, 2], [3, 4]] * [[1, 0], [0, 1], [1, 1]]",
         ["matrix*matrix requires left operand column count to match right operand row count (2 != 3)"]),
        ("[[1, 2], [3]] * [[1, 2], [3, 4]]",
         ["matrix*matrix left operand row length does not match right operand row count (1 != 2) at row 1"]),
        ("[[1, \"a\"], [3, 4]] * [[1, 2], [3, 4]]", Array(repeating: "Vector must contain only numbers. Problem at index 1", count: 2)),
        ("[] * [1]", ["Multiplication is undefined on empty vectors"]), ("[[]] * [1]",
         ["matrix*vector requires matrix column count to match vector length (0 != 1)"]),
        ("[\"a\", 2] * [1, 2]", ["undefined vector*vector multiplication where first elements are types string and number"]),
        ("[[1, 2]] * [[1], [2]]", []), ("[[1]] * [[]]", []),
    ]

    static let builtinCases: [(String, [String])] = [
        ("abs()", ["abs() number of parameters does not match: expected 1, found 0"]),
        ("abs(1, 2)", ["abs() number of parameters does not match: expected 1, found 2"]),
        ("sin(\"a\")", ["sin() parameter could not be converted: argument 0: expected number, found string (\"a\")"]),
        ("floor([1])", ["floor() parameter could not be converted: argument 0: expected number, found vector ([1])"]),
        ("sqrt(true)", ["sqrt() parameter could not be converted: argument 0: expected number, found bool (true)"]),
        ("abs(undef)", ["abs() parameter could not be converted: argument 0: expected number, found undefined (undef)"]),
        ("atan2(1)", ["atan2() number of parameters does not match: expected 2, found 1"]),
        ("atan2(1, \"a\")", ["atan2() parameter could not be converted: argument 1: expected number, found string (\"a\")"]),
        ("pow(1, 2, 3)", ["pow() number of parameters does not match: expected 2, found 3"]),
        ("log()", ["log() number of parameters does not match: expected 2, found 0"]),
        ("log(1, 2, 3)", ["log() number of parameters does not match: expected 2, found 3"]),
        ("log(2, \"a\")", ["log() parameter could not be converted: argument 1: expected number, found string (\"a\")"]),
        ("min()", ["min() number of parameters does not match: expected at least 1, found 0"]),
        ("min(\"a\")", ["min() parameter could not be converted: argument 0: expected number, found string (\"a\")"]),
        ("min([])", ["min() number of parameters does not match: expected at least 1 vector element, found 0"]),
        ("min(1, \"a\")", ["min() parameter could not be converted: argument 1: expected number, found string (\"a\")"]),
        ("min([1, \"a\"])", ["min() parameter could not be converted: vector element 1: expected number, found string (\"a\")"]),
        ("max(true, 1)", ["max() parameter could not be converted: argument 0: expected number, found bool (true)"]),
        ("norm(1, 2)", ["norm() number of parameters does not match: expected 1, found 2"]),
        ("norm(\"a\")", ["norm() parameter could not be converted: argument 0: expected vector, found string (\"a\")"]),
        ("norm([1, \"a\"])", ["Incorrect arguments to norm()"]),
        ("cross([1, 2, 3])", ["cross() number of parameters does not match: expected 2, found 1"]),
        ("cross(1, [1, 2, 3])", ["cross() parameter could not be converted: argument 0: expected vector, found number (1)"]),
        ("cross([1, 2, 3], [1, \"a\", 3])", ["Invalid value in parameter vector for cross()"]),
        ("cross([1, 2], [1, 2, 3])", ["Invalid vector size of parameter for cross()"]),
        ("cross([1, 2, 3, 4], [1, 2, 3, 4])", ["Invalid vector size of parameter for cross()"]),
        ("len([1], [2])", ["len() number of parameters does not match: expected 1, found 2"]),
        ("len(true)", ["len() parameter could not be converted: argument 0: expected string, found bool (true)"]),
        ("len([0:3])", ["len() parameter could not be converted: argument 0: expected string, found range ([0 : 1 : 3])"]),
        ("lookup(1)", ["lookup() number of parameters does not match: expected 2, found 1"]),
        ("lookup(1, 2)", ["lookup() parameter could not be converted: argument 1: expected vector, found number (2)"]),
        ("lookup(1, [1])", []), ("lookup(1, [[1, 2]], 3)", ["lookup() number of parameters does not match: expected 2, found 3"]),
        ("ord()", ["ord() number of parameters does not match: expected 1, found 0"]),
        ("ord(undef)", ["ord() parameter could not be converted: argument 0: expected string, found undefined (undef)"]),
        ("ord(\"\")", []), ("is_num()", ["is_num() number of parameters does not match: expected 1, found 0"]),
        ("is_undef(1, 2)", ["is_undef() number of parameters does not match: expected 1, found 2"]),
        ("version(1)", []), ("version_num(1)", []), ("concat()", []), ("str(1, [2])", []), ("chr([65, \"b\"])", []),
        ("search(\"a\", [\"a\", \"b\"])",
         ["Invalid entry in search vector at index 0, required number of values in the entry: 1. Invalid entry: \"a\""]),
        ("search(1, 2)", []),
    ]
}
