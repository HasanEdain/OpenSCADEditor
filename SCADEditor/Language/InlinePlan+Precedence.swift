import Foundation

nonisolated extension InlinePlan {

    /// How tightly an expression holds together, by the parser's levels
    /// (`Parser+Expressions`): `?:`, `let`, `assert`, `echo` and function
    /// literals loosest, then each binary level, prefix operators, `^`, and
    /// tightest calls, indexes, members and single values.
    static func tightness(of node: SyntaxNode) -> Int {
        switch node.kind {
        case .conditional, .letExpression, .assertExpression, .echoExpression, .functionLiteral: return loosest
        case .unary: return prefixLevel
        case .binary:
            guard let binary = BinaryExpression(node) else { return loosest }
            if binary.operator == .caret { return exponentLevel }
            return (Parser.binaryLevels.firstIndex { $0.contains(binary.operator) } ?? 0) + 1
        default: return tightest
        }
    }

    private static let loosest = 0
    /// After the binary levels, `1 ... Parser.binaryLevels.count`.
    private static var prefixLevel: Int { Parser.binaryLevels.count + 1 }
    private static var exponentLevel: Int { prefixLevel + 1 }
    private static var tightest: Int { exponentLevel + 1 }

    /// How tightly a value written where `use` is must hold together not to
    /// be pulled apart by `parent`: a binary's left operand at its own level,
    /// its right one level tighter (they group left to right; `^` to the
    /// right); a prefix's operand at the prefix level; what is called,
    /// indexed or a member taken of, tightest; a conditional's condition
    /// above the loosest; anywhere else, such as an argument, anything.
    static func needed(at use: SourceRange, in parent: SyntaxNode?) -> Int {
        guard let parent else { return loosest }
        switch parent.kind {
        case .binary:
            guard let binary = BinaryExpression(parent) else { return tightest }
            let isLeft = binary.left.range == use
            if binary.operator == .caret { return isLeft ? tightest : prefixLevel }
            let level = tightness(of: parent)
            return isLeft ? level : level + 1
        case .unary: return prefixLevel
        case .index, .member, .call:
            // The thing indexed, taken a member of or called comes first; what is inside brackets is loose.
            return parent.nodes.first?.range == use ? tightest : loosest
        case .conditional: return parent.nodes.first?.range == use ? loosest + 1 : loosest
        default: return loosest
        }
    }

    /// The innermost node holding `range` as a child, the node of exactly
    /// `range` itself excluded.
    static func parent(of range: SourceRange, in root: SyntaxNode) -> SyntaxNode? {
        var found: SyntaxNode?
        root.walk { node in
            if node.nodes.contains(where: { $0.range == range }) { found = node }
        }
        return found
    }
}
