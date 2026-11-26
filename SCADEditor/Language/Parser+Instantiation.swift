import Foundation

/// The statements that draw or wrap others: module calls, modifiers, `if`,
/// and `for`, `let`, `assert`, `echo` used as statements.
nonisolated extension Parser {

    static let modifiers: [Symbol] = [.bang, .hash, .percent, .star]

    /// What may follow a module call, `if`, `for` and the like: `;`, a block,
    /// or another call. An assignment or definition can't (OpenSCAD refuses
    /// `if (c) x = 1;`); it becomes a missing node here, consuming nothing.
    mutating func child() -> SyntaxElement {
        switch peek() {
        case .symbol(.semicolon):
            return node(.emptyStatement, bump())
        case .symbol(.openBrace):
            return block()
        case .keyword(.include):
            // OpenSCAD's include is textual, so its file may be a child.
            return fileStatement(.includeStatement)
        default:
            return instantiation()
        }
    }

    /// A module call, a modifier before one, `if`, or a keyword statement.
    mutating func instantiation() -> SyntaxElement {
        switch peek() {
        case .symbol(let symbol) where Self.modifiers.contains(symbol):
            return node(.modifier, bump() + trivia() + [instantiation()])
        case .keyword(.if):
            return ifStatement()
        case .keyword(.for) where peek(1) == .symbol(.openParen):
            return keywordStatement(.forStatement)
        case .keyword(.let) where peek(1) == .symbol(.openParen):
            return keywordStatement(.letStatement)
        case .keyword(.assert) where peek(1) == .symbol(.openParen):
            return keywordStatement(.assertStatement)
        case .keyword(.echo) where peek(1) == .symbol(.openParen):
            return keywordStatement(.echoStatement)
        case .identifier where peek(1) == .symbol(.openParen):
            return keywordStatement(.moduleCall)
        default:
            return .node(SyntaxNode(missing: .error, at: offset))
        }
    }

    /// `word(arguments) child`, for a module call or a keyword statement.
    private mutating func keywordStatement(_ kind: SyntaxKind) -> SyntaxElement {
        var children = bump() + trivia()
        children.append(argumentList())
        children += trivia()
        children.append(child())
        return node(kind, children)
    }

    /// `if (condition) child`, optionally `else child`.
    private mutating func ifStatement() -> SyntaxElement {
        var children = bump() + expect(.openParen) + trivia()
        children.append(expression())
        children += expect(.closeParen) + trivia()
        children.append(child())
        if at(.else) {
            children += trivia()
            var elseChildren = bump() + trivia()
            elseChildren.append(child())
            children.append(node(.elseClause, elseChildren))
        }
        return node(.ifStatement, children)
    }
}
