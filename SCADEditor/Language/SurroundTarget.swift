import Foundation

/// What Surround With… wraps: a selected run of whole sibling statements,
/// or with no selection the statement whose own text holds the first `(`,
/// `[` or `{` after the caret, read from the tokens as bracket balancing
/// reads them (never in a string or comment). It must be finished, define
/// no name, and keep the model as one child (`ChildGrouping`).
nonisolated struct SurroundTarget: Equatable, Sendable {

    /// The statements wrapped, in order.
    let statements: [SyntaxNode]

    /// From the first statement's start to the last's end.
    let range: SourceRange

    /// What `selection` (empty for a caret) wraps in the document of `resolution`, or why nothing.
    static func find(_ selection: SourceRange, in resolution: ScopeResolution) -> Result<SurroundTarget, SurroundRefusal> {
        guard let tree = resolution.trees[resolution.file] else { return .failure(.notWhole) }
        let statements: [SyntaxNode]
        if selection.isEmpty {
            switch statement(after: selection.start, in: tree) {
            case .success(let found): statements = [found]
            case .failure(let refusal): return .failure(refusal)
            }
        } else {
            guard let found = ExtractSelection.find(selection, in: tree), found.kind == .statements else {
                return .failure(.notWhole)
            }
            statements = found.nodes
        }
        if ChildGrouping.flattened(statements).contains(where: definesName) { return .failure(.definesName) }
        if let refusal = ChildGrouping.refusal(wrapping: statements, in: tree, resolution: resolution) {
            return .failure(.grouping(refusal))
        }
        guard let first = statements.first, let last = statements.last,
              let range = SourceRange(start: first.range.start, end: last.range.end) else { return .failure(.notWhole) }
        return .success(SurroundTarget(statements: statements, range: range))
    }

    /// The finished statement whose own text holds the first opener at or after `offset`.
    static func statement(after offset: SourceOffset, in tree: SyntaxTree) -> Result<SyntaxNode, SurroundRefusal> {
        let openers: Set<TokenKind> = [.symbol(.openParen), .symbol(.openBracket), .symbol(.openBrace)]
        guard let opener = tree.root.tokens.first(where: { $0.range.start >= offset && openers.contains($0.kind) }) else {
            return .failure(.noOpener)
        }
        guard BracketPairs(tree).partner(of: opener.range.start) != nil else { return .failure(.unbalanced) }
        guard let found = owner(of: opener.range.start, in: tree.root) else { return .failure(.notWhole) }
        return found.isClosed ? .success(found) : .failure(.notClosed)
    }

    /// The innermost statement holding `offset`; a block that is another
    /// statement's body (a call's, an `if`'s) counts as that statement's text.
    private static func owner(of offset: SourceOffset, in root: SyntaxNode) -> SyntaxNode? {
        var holding: [SyntaxNode] = []
        root.walk { node in
            if node.isStatement, node.range.start <= offset, offset < node.range.end { holding.append(node) }
        }
        guard let innermost = holding.last else { return nil }
        guard innermost.kind == .block, let parent = root.ancestors(of: innermost)?.last,
              parent.kind != .block, parent.kind != .sourceFile else { return innermost }
        // A body inside an `else` belongs to the `if` holding it.
        if parent.kind == .elseClause { return holding.dropLast().last }
        return parent.isStatement ? parent : innermost
    }

    private static func definesName(_ statement: SyntaxNode) -> Bool {
        switch statement.kind {
        case .assignment, .moduleDefinition, .functionDefinition, .useStatement, .includeStatement: true
        default: false
        }
    }
}
