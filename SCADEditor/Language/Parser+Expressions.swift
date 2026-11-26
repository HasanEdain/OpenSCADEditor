import Foundation

/// Expressions, with OpenSCAD 2026.10.31's precedence (checked against it;
/// see ARCHITECTURE), loosest first:
/// `?:` · `||` · `&&` · `==` `!=` · `<` `<=` `>` `>=` · `|` · `&` · `<<` `>>` ·
/// `+` `-` · `*` `/` `%` · prefix `-` `+` `!` `~` · `^` · call, index, member.
/// Binary operators group left to right; `^` and `?:` group right to left.
nonisolated extension Parser {

    /// The binary levels, loosest first.
    static let binaryLevels: [[Symbol]] = [
        [.or], [.and], [.equal, .notEqual], [.less, .lessOrEqual, .greater, .greaterOrEqual],
        [.bitOr], [.bitAnd], [.shiftLeft, .shiftRight], [.plus, .minus], [.star, .slash, .percent],
    ]

    static let prefixOperators: [Symbol] = [.minus, .plus, .bang, .bitNot]

    /// An expression: a function literal; `let`, `assert` or `echo` before
    /// an expression; or a conditional.
    mutating func expression() -> SyntaxElement {
        if at(.function), peek(1) == .symbol(.openParen) {
            return node(.functionLiteral, bump() + trivia() + [parameterList()] + trivia() + [expression()])
        }
        for (keyword, kind) in [(Keyword.let, SyntaxKind.letExpression), (.assert, .assertExpression),
                                (.echo, .echoExpression)] where at(keyword) && peek(1) == .symbol(.openParen) {
            let head = bump() + trivia() + [argumentList()]
            // `assert(…)` and `echo(…)` may end where the expression does;
            // `let(…)` needs its body.
            if kind != .letExpression, atExpressionEnd { return node(kind, head) }
            return node(kind, head + trivia() + [expression()])
        }
        let condition = binary(level: 0)
        guard at(.question) else { return condition }
        var children = [condition] + bump() + trivia()
        children.append(expression())
        children += expect(.colon) + trivia()
        children.append(expression())
        return node(.conditional, children)
    }

    /// Whether the next token ends an expression: `)`, `]`, `,`, `;`, the
    /// `:` of a conditional (`c ? echo("…") : 0`, as BOSL2 writes it), or
    /// the end of the file.
    private var atExpressionEnd: Bool {
        guard let next = peek() else { return true }
        return [.symbol(.closeParen), .symbol(.closeBracket), .symbol(.comma), .symbol(.semicolon),
                .symbol(.colon)].contains(next)
    }

    /// Binary operators from `level` down, each level grouping left to right.
    mutating func binary(level: Int) -> SyntaxElement {
        guard level < Self.binaryLevels.count else { return prefix() }
        var left = binary(level: level + 1)
        while case .symbol(let symbol)? = peek(), Self.binaryLevels[level].contains(symbol) {
            let children = [left] + bump() + trivia() + [binary(level: level + 1)]
            left = node(.binary, children)
        }
        return left
    }

    /// Prefix `-`, `+`, `!`, `~`, which bind looser than `^`.
    mutating func prefix() -> SyntaxElement {
        if case .symbol(let symbol)? = peek(), Self.prefixOperators.contains(symbol) {
            return node(.unary, bump() + trivia() + [prefix()])
        }
        return exponent()
    }

    /// `^`, whose right side may itself be prefixed, so `2 ^ -1` works and
    /// `2 ^ 3 ^ 2` groups to the right.
    mutating func exponent() -> SyntaxElement {
        let base = postfix()
        guard at(.caret) else { return base }
        return node(.binary, [base] + bump() + trivia() + [prefix()])
    }

    /// Calls `f(…)`, indexes `v[…]` and members `v.x`, applied left to right.
    mutating func postfix() -> SyntaxElement {
        var value = primary()
        while true {
            if at(.openParen) {
                value = node(.call, [value] + trivia() + [argumentList()])
            } else if at(.openBracket) {
                var children = [value] + bump() + trivia()
                children.append(expression())
                value = node(.index, children + expect(.closeBracket))
            } else if at(.dot) {
                let children = [value] + bump()
                let name = peek() == .identifier ? bump() : [.node(SyntaxNode(missing: .error, at: offset))]
                value = node(.member, children + name)
            } else {
                return value
            }
        }
    }
}
