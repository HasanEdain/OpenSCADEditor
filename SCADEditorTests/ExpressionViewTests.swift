import Foundation
import Testing
@testable import SCADEditor

@Suite("Expression views — typed reads of binary and unary nodes")
struct ExpressionViewTests {

    private func root(_ text: String) throws -> (SourceText, SyntaxNode) {
        let tree = Parser.parseExpression(SourceText(text))
        return (tree.source, try #require(tree.root.nodes.first))
    }

    @Test func readsABinaryExpression() throws {
        let (source, node) = try root("a + b * c")
        let binary = try #require(BinaryExpression(node))
        #expect(binary.operator == .plus)
        #expect(source.string(in: binary.left.range) == "a")
        #expect(source.string(in: binary.right.range) == "b * c")
        #expect(BinaryExpression(binary.right)?.operator == .star)
    }

    @Test func readsAUnaryExpression() throws {
        let (source, node) = try root("-x ^ 2")
        let unary = try #require(UnaryExpression(node))
        #expect(unary.operator == .minus)
        #expect(source.string(in: unary.operand.range) == "x ^ 2")
    }

    @Test func viewsRefuseOtherKinds() throws {
        let (_, name) = try root("x")
        #expect(BinaryExpression(name) == nil)
        #expect(UnaryExpression(name) == nil)
        let (_, unary) = try root("-x")
        #expect(BinaryExpression(unary) == nil)
    }

    @Test func aBinaryWithAMissingOperandStillHasTwoOperands() throws {
        let (_, node) = try root("1 +")
        let binary = try #require(BinaryExpression(node))
        #expect(binary.right.isMissing)
    }
}
