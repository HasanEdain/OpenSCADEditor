import Foundation

/// List comprehensions: the generator elements a vector may hold.
nonisolated extension Parser {

    /// Whether the next tokens start a generator rather than an expression.
    var atGenerator: Bool {
        switch peek() {
        case .keyword(.for), .keyword(.if), .keyword(.each): true
        case .symbol(.openParen):
            [.keyword(.for), .keyword(.if), .keyword(.each)].contains(peek(1))
        default: false
        }
    }

    /// One vector element: a generator, or an expression.
    /// `for (…) element` (also C-style `for (init; condition; update)`),
    /// `if (…) element else element`, `each element`, `let (…) element`, and
    /// a parenthesized generator `(for … )`.
    mutating func element() -> SyntaxElement {
        switch peek() {
        case .keyword(.for):
            return comprehensionFor()
        case .keyword(.if):
            var children = bump() + expect(.openParen) + trivia()
            children.append(expression())
            children += expect(.closeParen) + trivia()
            children.append(element())
            if at(.else) {
                children += bump() + trivia()
                children.append(element())
            }
            return node(.comprehensionIf, children)
        case .keyword(.each):
            return node(.comprehensionEach, bump() + trivia() + [element()])
        case .keyword(.let) where peek(1) == .symbol(.openParen):
            var children = bump() + trivia()
            children.append(argumentList())
            return node(.comprehensionLet, children + trivia() + [element()])
        case .symbol(.openParen) where atGenerator:
            var children = bump() + trivia()
            children.append(element())
            return node(.parenthesized, children + expect(.closeParen))
        default:
            return expression()
        }
    }

    /// `for (bindings) element`, or the C-style `for (init; condition; update) element`.
    private mutating func comprehensionFor() -> SyntaxElement {
        var children = bump() + expect(.openParen)
        children += bindings()
        var kind = SyntaxKind.comprehensionFor
        if at(.semicolon) {
            kind = .comprehensionCFor
            children += bump() + trivia()
            children.append(expression())
            children += expect(.semicolon)
            children += bindings()
        }
        children += expect(.closeParen) + trivia()
        children.append(element())
        return node(kind, children)
    }

    /// `name = value, …`, as arguments, up to `)` or `;`.
    private mutating func bindings() -> [SyntaxElement] {
        var children: [SyntaxElement] = []
        while let next = peek(), next != .symbol(.closeParen), next != .symbol(.semicolon) {
            let before = position
            children += trivia()
            var argument: [SyntaxElement] = []
            if peek() == .identifier || peek() == .specialVariable, peek(1) == .symbol(.assign) {
                argument = bump() + bump() + trivia()
            }
            argument.append(expression())
            children.append(node(.argument, argument))
            if at(.comma) {
                children += bump()
            } else if position == before || !(at(.closeParen) || at(.semicolon)) {
                break
            }
        }
        return children
    }
}
