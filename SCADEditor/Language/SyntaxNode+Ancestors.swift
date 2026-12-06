import Foundation

nonisolated extension SyntaxNode {

    /// The nodes from this one down to `target`'s parent, outermost first;
    /// `nil` if `target` isn't under this node. A node is found by its kind
    /// and range, which no two nodes of a tree share.
    func ancestors(of target: SyntaxNode) -> [SyntaxNode]? {
        guard range.start <= target.range.start, target.range.end <= range.end else { return nil }
        for child in nodes where child.range.start <= target.range.start && target.range.end <= child.range.end {
            if child.kind == target.kind, child.range == target.range { return [self] }
            if let below = child.ancestors(of: target) { return [self] + below }
        }
        return nil
    }

    /// The name a module call calls: its first identifier.
    var callee: Token? {
        significantTokens.first { $0.kind == .identifier }
    }

    /// The statement a module call, a keyword statement or a modifier
    /// applies to: its last child statement.
    var childStatement: SyntaxNode? {
        nodes.last { $0.isStatement }
    }
}
