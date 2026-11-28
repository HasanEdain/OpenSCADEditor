import Foundation

/// A node of the lossless syntax tree: a kind and its children, in source
/// order. Its children are contiguous (each starts where the one before
/// ends), so a node covers its range exactly, missing and repeating nothing.
/// A node with no children stands for something absent, such as a missing
/// expression, and covers an empty range where it would have been.
nonisolated struct SyntaxNode: Hashable, Sendable {

    let kind: SyntaxKind
    let children: [SyntaxElement]
    let range: SourceRange

    /// `nil` if `children` is empty or not contiguous.
    init?(kind: SyntaxKind, children: [SyntaxElement]) {
        guard let first = children.first, let last = children.last,
              zip(children, children.dropFirst()).allSatisfy({ $0.range.end == $1.range.start }),
              let range = SourceRange(start: first.range.start, end: last.range.end) else { return nil }
        self.kind = kind
        self.children = children
        self.range = range
    }

    /// A node with no children: something absent, at `offset`.
    init(missing kind: SyntaxKind, at offset: SourceOffset) {
        self.kind = kind
        children = []
        range = SourceRange(emptyAt: offset)
    }

    var isMissing: Bool { children.isEmpty }

    /// Every token under this node, in source order, trivia included, in
    /// one array (not one per level).
    var tokens: [Token] {
        var tokens: [Token] = []
        forEachToken { tokens.append($0) }
        return tokens
    }

    /// Calls `visit` on every token under this node, in source order,
    /// trivia included, making nothing.
    func forEachToken(_ visit: (Token) -> Void) {
        for child in children {
            switch child {
            case .token(let token): visit(token)
            case .node(let node): node.forEachToken(visit)
            }
        }
    }

    /// The child nodes, in order.
    var nodes: [SyntaxNode] {
        children.compactMap { if case .node(let node) = $0 { node } else { nil } }
    }

    /// The child tokens that aren't trivia, in order.
    var significantTokens: [Token] {
        children.compactMap { if case .token(let token) = $0, !token.kind.isTrivia { token } else { nil } }
    }

    /// The innermost node whose range contains `offset` (its start included,
    /// its end excluded), starting from this one; `nil` if this node doesn't.
    func innermost(containing offset: SourceOffset) -> SyntaxNode? {
        guard range.start <= offset, offset < range.end else { return nil }
        for node in nodes {
            if let inner = node.innermost(containing: offset) { return inner }
        }
        return self
    }

    /// Calls `visit` on this node and every node under it, parents first.
    func walk(_ visit: (SyntaxNode) -> Void) {
        visit(self)
        for case .node(let node) in children { node.walk(visit) }
    }
}
