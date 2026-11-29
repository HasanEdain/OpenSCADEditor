import Foundation

/// What a selection can be extracted as: a run of whole sibling statements
/// (a module), or one whole expression (a function). Spaces and comments at
/// its edges don't count; a selection cutting a token, statement or
/// expression in half is neither.
nonisolated struct ExtractSelection: Equatable, Sendable {

    enum Kind: Equatable, Sendable {
        case statements, expression
    }

    let kind: Kind
    /// From the first statement's or the expression's start to the last's end.
    let range: SourceRange
    let nodes: [SyntaxNode]

    static let expressionKinds: Set<SyntaxKind> = [
        .literal, .name, .parenthesized, .vector, .range, .index, .member, .call, .unary, .binary,
        .conditional, .letExpression, .assertExpression, .echoExpression, .functionLiteral,
    ]

    /// The statements or expression `selection` covers in `tree`, if it covers whole ones.
    static func find(_ selection: SourceRange, in tree: SyntaxTree) -> ExtractSelection? {
        guard let trimmed = significant(selection, in: tree.root) else { return nil }
        if let statements = statements(exactly: trimmed, in: tree.root) {
            return ExtractSelection(kind: .statements, range: trimmed, nodes: statements)
        }
        var expression: SyntaxNode?
        tree.root.walk { node in
            if expression == nil, expressionKinds.contains(node.kind), node.range == trimmed { expression = node }
        }
        return expression.map { ExtractSelection(kind: .expression, range: trimmed, nodes: [$0]) }
    }

    /// `selection` without the spaces and comments at its edges; `nil` if it
    /// holds none of the code, or cuts a token.
    private static func significant(_ selection: SourceRange, in root: SyntaxNode) -> SourceRange? {
        var first: SourceOffset?, last: SourceOffset?, cut = false
        root.forEachToken { token in
            let inside = selection.start <= token.range.start && token.range.end <= selection.end
            let overlaps = token.range.start < selection.end && selection.start < token.range.end
            if overlaps, !inside, !token.kind.isTrivia { cut = true }
            guard inside, !token.kind.isTrivia else { return }
            if first == nil { first = token.range.start }
            last = token.range.end
        }
        guard !cut, let first, let last else { return nil }
        return SourceRange(start: first, end: last)
    }

    /// A run of sibling statements from `range`'s start to its end, under any node.
    private static func statements(exactly range: SourceRange, in root: SyntaxNode) -> [SyntaxNode]? {
        var found: [SyntaxNode]?
        root.walk { node in
            guard found == nil else { return }
            let children = node.nodes
            guard let first = children.firstIndex(where: { $0.isStatement && $0.range.start == range.start }),
                  let last = children.firstIndex(where: { $0.isStatement && $0.range.end == range.end }),
                  first <= last else { return }
            let run = Array(children[first ... last])
            if run.allSatisfy(\.isStatement) { found = run }
        }
        return found
    }
}
