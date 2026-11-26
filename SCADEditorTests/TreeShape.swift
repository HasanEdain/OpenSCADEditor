import Foundation
@testable import SCADEditor

/// Prints a tree's structure compactly for tests: `(+ 1 (* 2 3))`. Trivia is
/// left out; a missing node prints as `<missing>`, an error node as
/// `<error …>`.
enum TreeShape {

    static func of(_ tree: SyntaxTree) -> String {
        let parts = tree.root.children.compactMap { shape($0, tree.source) }
        return parts.joined(separator: " ")
    }

    static func shape(_ element: SyntaxElement, _ source: SourceText) -> String? {
        switch element {
        case .token(let token):
            return token.kind.isTrivia ? nil : source.string(in: token.range)
        case .node(let node):
            return shape(node, source)
        }
    }

    static func shape(_ node: SyntaxNode, _ source: SourceText) -> String {
        if node.isMissing { return "<missing>" }
        let parts = node.children.compactMap { shape($0, source) }
        switch node.kind {
        case .literal, .name:
            return parts.joined()
        case .binary:
            return "(\(parts[1]) \(parts[0]) \(parts[2]))"
        case .unary:
            return "(\(parts[0]) \(parts[1]))"
        case .conditional:
            return "(? \(parts[0]) \(parts[2]) \(parts[4]))"
        case .error:
            return "<error \(parts.joined(separator: " "))>"
        default:
            return "(\(node.kind) \(parts.joined(separator: " ")))"
        }
    }

    /// Whether the tree holds any error or missing node, or error token. An
    /// empty file's root has no children, which is not an error.
    static func hasErrors(_ node: SyntaxNode) -> Bool {
        var found = false
        node.walk { if $0.kind == .error || ($0.isMissing && $0.kind != .sourceFile) { found = true } }
        return found || node.tokens.contains { $0.kind.isError }
    }
}
