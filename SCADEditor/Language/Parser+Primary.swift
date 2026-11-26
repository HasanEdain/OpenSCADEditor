import Foundation

/// The smallest expressions, and the bracketed lists they use.
nonisolated extension Parser {

    /// A literal, a name, a parenthesized expression, or a vector or range.
    /// Anything else is a missing `error` node, consuming nothing.
    mutating func primary() -> SyntaxElement {
        switch peek() {
        case .number, .string, .keyword(.true), .keyword(.false), .keyword(.undef):
            return node(.literal, bump())
        case .identifier, .specialVariable:
            return node(.name, bump())
        case .symbol(.openParen):
            var children = bump() + trivia()
            children.append(expression())
            return node(.parenthesized, children + expect(.closeParen))
        case .symbol(.openBracket):
            return vectorOrRange()
        default:
            return .node(SyntaxNode(missing: .error, at: offset))
        }
    }

    /// `[]`, `[a, b, c]` (a trailing comma allowed), `[a : b]` or
    /// `[a : step : b]`. Vector elements may be generators (list comprehensions).
    mutating func vectorOrRange() -> SyntaxElement {
        var children = bump()
        if at(.closeBracket) { return node(.vector, children + bump()) }
        children += trivia()
        let startsWithGenerator = atGenerator || (at(.let) && peek(1) == .symbol(.openParen))
        children.append(element())
        if at(.colon), !startsWithGenerator {
            children += bump() + trivia()
            children.append(expression())
            if at(.colon) {
                children += bump() + trivia()
                children.append(expression())
            }
            return node(.range, children + expect(.closeBracket))
        }
        while at(.comma) {
            children += bump()
            if at(.closeBracket) { break }
            children += trivia()
            children.append(element())
        }
        return node(.vector, children + expect(.closeBracket))
    }

    /// `( … )` holding arguments, each `expression` or `name = expression`,
    /// separated by commas (a trailing comma allowed).
    mutating func argumentList() -> SyntaxElement {
        list(of: .argumentList) { parser in
            var children: [SyntaxElement] = []
            if parser.peek() == .identifier || parser.peek()?.isSpecialVariable == true,
               parser.peek(1) == .symbol(.assign) {
                children = parser.bump() + parser.bump() + parser.trivia()
            }
            children.append(parser.expression())
            return parser.node(.argument, children)
        }
    }

    /// `( … )` holding parameters, each `name` or `name = default`.
    mutating func parameterList() -> SyntaxElement {
        list(of: .parameterList) { parser in
            guard parser.peek() == .identifier || parser.peek()?.isSpecialVariable == true else {
                return .node(SyntaxNode(missing: .error, at: parser.offset))
            }
            var children = parser.bump()
            if parser.at(.assign) {
                children += parser.bump() + parser.trivia()
                children.append(parser.expression())
            }
            return parser.node(.parameter, children)
        }
    }

    /// A parenthesized, comma-separated list whose items `item` parses. Stops
    /// at `)` or at an item that consumes nothing, so it always ends.
    private mutating func list(of kind: SyntaxKind,
                               item: (inout Parser) -> SyntaxElement) -> SyntaxElement {
        var children = expect(.openParen)
        while !at(.closeParen), peek() != nil {
            let before = position
            children += trivia()
            children.append(item(&self))
            if at(.comma) {
                children += bump()
            } else if position == before || !at(.closeParen) {
                break
            }
        }
        return node(kind, children + expect(.closeParen))
    }
}

nonisolated extension TokenKind {
    var isSpecialVariable: Bool { self == .specialVariable }
}
