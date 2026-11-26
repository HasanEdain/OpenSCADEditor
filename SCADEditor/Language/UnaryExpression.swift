import Foundation

/// A typed view of a `unary` node: `operator operand`.
nonisolated struct UnaryExpression: Sendable {

    let node: SyntaxNode
    let `operator`: Symbol
    let operand: SyntaxNode

    /// `nil` unless `node` is a `unary` node with one operator and one operand.
    init?(_ node: SyntaxNode) {
        guard node.kind == .unary, node.nodes.count == 1,
              case .symbol(let symbol)? = node.significantTokens.first?.kind else { return nil }
        self.node = node
        `operator` = symbol
        operand = node.nodes[0]
    }
}
