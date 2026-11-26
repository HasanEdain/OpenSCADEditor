import Foundation

/// A child in the syntax tree: a token (trivia included) or a node.
nonisolated enum SyntaxElement: Hashable, Sendable {
    case token(Token)
    case node(SyntaxNode)

    var range: SourceRange {
        switch self {
        case .token(let token): token.range
        case .node(let node): node.range
        }
    }
}
