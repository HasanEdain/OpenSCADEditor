import Foundation

/// Whether a statement is finished: ended by its own terminator, which is
/// when the editor shows its messages while the caret is in it
/// (`MarkerSettling`).
nonisolated extension SyntaxNode {

    /// The kinds that are statements, each ending in its own way.
    static let statementKinds: Set<SyntaxKind> = [
        .emptyStatement, .assignment, .moduleDefinition, .functionDefinition, .block, .moduleCall,
        .ifStatement, .forStatement, .letStatement, .assertStatement, .echoStatement,
        .useStatement, .includeStatement, .modifier,
    ]

    var isStatement: Bool { Self.statementKinds.contains(kind) }

    /// Whether this statement ends with its terminator: its `;`, the `}`
    /// closing its block, or, for one that ends in another statement (`for`,
    /// `if`, `else`, a modifier, a module body without braces), that
    /// statement closed. `use` and `include` need none. A terminator the
    /// parser had to supply (a missing node) doesn't count.
    var isClosed: Bool {
        if kind == .useStatement || kind == .includeStatement { return !isMissing }
        guard let last = children.last(where: { element in
            if case .token(let token) = element { return !token.kind.isTrivia }
            return true
        }) else { return false }
        switch last {
        case .token(let token):
            return token.kind == .symbol(kind == .block ? .closeBrace : .semicolon)
        case .node(let node):
            guard !node.isMissing, kind != .block else { return false }
            return (node.isStatement || node.kind == .elseClause) && node.isClosed
        }
    }
}
