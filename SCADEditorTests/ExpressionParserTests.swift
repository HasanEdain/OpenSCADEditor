import Foundation
import Testing
@testable import SCADEditor

@Suite("Parser — expressions with OpenSCAD's precedence")
struct ExpressionParserTests {

    private func parse(_ text: String) -> SyntaxTree { Parser.parseExpression(SourceText(text)) }
    private func shape(_ text: String) -> String { TreeShape.of(parse(text)) }

    /// Each answer is how OpenSCAD 2026.10.31 groups the expression, shown by
    /// running it (ARCHITECTURE → Expressions).
    @Test(arguments: [
        ("1 + 2 * 3", "(+ 1 (* 2 3))"),
        ("10 - 4 - 3", "(- (- 10 4) 3)"),
        ("1 + 2 * 3 ^ 2 % 5", "(+ 1 (% (* 2 (^ 3 2)) 5))"),
        ("2 ^ 3 ^ 2", "(^ 2 (^ 3 2))"),
        ("-x ^ 2", "(- (^ x 2))"),
        ("-x ^ 2 ^ 2", "(- (^ x (^ 2 2)))"),
        ("!x ^ 2", "(! (^ x 2))"),
        ("2 ^ -1", "(^ 2 (- 1))"),
        ("- -a", "(- (- a))"),
        ("~2 ^ 2", "(~ (^ 2 2))"),
        ("~1 + 1", "(+ (~ 1) 1)"),
        ("1 + 1 << 1", "(<< (+ 1 1) 1)"),
        ("5 & 3 + 1", "(& 5 (+ 3 1))"),
        ("4 | 1 & 2", "(| 4 (& 1 2))"),
        ("1 << 2 & 3", "(& (<< 1 2) 3)"),
        ("1 | 2 < 3", "(< (| 1 2) 3)"),
        ("3 == 3 & 1", "(== 3 (& 3 1))"),
        ("16 >> 2 >> 1", "(>> (>> 16 2) 1)"),
        ("1 < 2 < 3", "(< (< 1 2) 3)"),
        ("1 < 2 == true", "(== (< 1 2) true)"),
        ("true && false || true", "(|| (&& true false) true)"),
        ("a ? b : c ? d : e", "(? a b (? c d e))"),
        ("1 | 2 ? 7 : 8", "(? (| 1 2) 7 8)"),
        ("(1 + 2) * 3", "(* (parenthesized ( (+ 1 2) )) 3)"),
    ])
    func groupsAsOpenSCADDoes(_ text: String, _ expected: String) {
        #expect(shape(text) == expected)
    }

    @Test func readsPostfixLeftToRight() {
        #expect(shape("m[1][0]") == "(index (index m [ 1 ]) [ 0 ])")
        #expect(shape("f(3)") == "(call f (argumentList ( (argument 3) )))")
        #expect(shape("v.x") == "(member v . x)")
        #expect(shape("-v[1]") == "(- (index v [ 1 ]))")
    }

    @Test func readsVectorsAndRanges() {
        #expect(shape("[]") == "(vector [ ])")
        #expect(shape("[1, 2, ]") == "(vector [ 1 , 2 , ])")
        #expect(shape("[[1], 2]") == "(vector [ (vector [ 1 ]) , 2 ])")
        #expect(shape("[0:3]") == "(range [ 0 : 3 ])")
        #expect(shape("[0:2:6][1]") == "(index (range [ 0 : 2 : 6 ]) [ 1 ])")
    }

    @Test func readsNamedArgumentsAndFunctionForms() {
        #expect(shape("f(1, b = 2)") == "(call f (argumentList ( (argument 1) , (argument b = 2) )))")
        #expect(shape("f(a == 2)") == "(call f (argumentList ( (argument (== a 2)) )))")
        #expect(shape("function(x, y = 2) x * y")
                == "(functionLiteral function (parameterList ( (parameter x) , (parameter y = 2) )) (* x y))")
        #expect(shape("let(a = 1) a + 1") == "(letExpression let (argumentList ( (argument a = 1) )) (+ a 1))")
        #expect(shape("assert(true) 5") == "(assertExpression assert (argumentList ( (argument true) )) 5)")
        #expect(shape("(function(x) x + 1)(4)").hasPrefix("(call (parenthesized"))
    }

    @Test func keepsEveryCharacterIncludingTrivia() {
        for text in ["  1 /* a */ + // b\n 2  ", "f ( 1 ,\n b = 2 )", "[ 0 : 2 : 6 ]", "a ? /*t*/ b : c"] {
            let tree = parse(text)
            #expect(tree.isLossless, "\(text)")
            #expect(!TreeShape.hasErrors(tree.root), "\(text)")
        }
    }

    @Test func aMissingOperandIsAMissingNodeAndStaysLossless() {
        let tree = parse("1 +")
        #expect(tree.isLossless)
        #expect(TreeShape.of(tree) == "(+ 1 <missing>)")
    }

    @Test func textAfterTheExpressionIsKeptInAnErrorNode() {
        let tree = parse("1 2")
        #expect(tree.isLossless)
        #expect(TreeShape.of(tree) == "1 <error 2>")
    }

    @Test func unclosedBracketsAreMarkedMissingNotLost() {
        for text in ["(1 + 2", "[1, 2", "f(1", "m[0"] {
            let tree = parse(text)
            #expect(tree.isLossless, "\(text)")
            #expect(TreeShape.hasErrors(tree.root), "\(text)")
        }
    }

    @Test func anEmptyExpressionIsMissing() {
        let tree = parse("")
        #expect(tree.isLossless)
        #expect(TreeShape.of(tree) == "<missing>")
    }

    /// Every asserted expression in the Expressions fixtures parses with no
    /// errors and reprints exactly. List comprehensions (`[for …]`) are
    /// parsed by `parser-statements` and checked there.
    @Test func parsesEveryAssertedExpressionInTheFixtures() throws {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Fixtures/Language/Expressions")
        var count = 0
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
            where line.hasPrefix("assert(") && line.hasSuffix(");") && !line.contains("[for ") {
                let inner = String(line.dropFirst("assert(".count).dropLast(");".count))
                let tree = parse(inner)
                #expect(tree.isLossless, "\(file.lastPathComponent): \(inner)")
                #expect(!TreeShape.hasErrors(tree.root), "\(file.lastPathComponent): \(inner)")
                count += 1
            }
        }
        #expect(count > 50)
    }
}
