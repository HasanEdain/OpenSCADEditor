import Foundation

/// A typed view of a `binary` node: `left operator right`.
nonisolated struct BinaryExpression: Sendable {

    let node: SyntaxNode
    let left: SyntaxNode
    let `operator`: Symbol
    let right: SyntaxNode

    /// `nil` unless `node` is a `binary` node with two operands around one
    /// operator symbol.
    init?(_ node: SyntaxNode) {
        let operands = node.nodes
        guard node.kind == .binary, operands.count == 2,
              case .symbol(let symbol)? = node.significantTokens.first?.kind else { return nil }
        self.node = node
        left = operands[0]
        `operator` = symbol
        right = operands[1]
    }
}
