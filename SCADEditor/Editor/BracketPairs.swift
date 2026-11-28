import Foundation

/// Which bracket closes which, from the tree: an opening and a closing
/// bracket pair when they are direct tokens of the same node, so a bracket
/// inside a string or comment, or one the parser found no partner for, pairs
/// with nothing.
nonisolated struct BracketPairs: Sendable {

    /// The bracket closing `symbol`, if it opens one.
    private static func closer(of symbol: Symbol) -> Symbol? {
        switch symbol {
        case .openParen: .closeParen
        case .openBracket: .closeBracket
        case .openBrace: .closeBrace
        default: nil
        }
    }

    /// Every pair, opening bracket first, outermost first in source order.
    let pairs: [(open: SourceRange, close: SourceRange)]
    /// Each bracket's partner, both ways round, by the bracket's start.
    private let partner: [SourceOffset: SourceRange]

    init(_ tree: SyntaxTree) {
        var builder = Builder()
        tree.root.walk { node in
            builder.open.removeAll(keepingCapacity: true)
            for child in node.children {
                guard case .token(let token) = child else { continue }
                builder.add(token)
            }
        }
        self.init(builder)
    }

    /// Pairs by counting brackets in `tokens`, as typing needs before the
    /// analysis lands: strings and comments are tokens of their own, so a
    /// bracket in one isn't counted, and a closer that matches no open
    /// bracket pairs with nothing.
    init(counting tokens: [Token]) {
        var builder = Builder()
        for token in tokens { builder.add(token) }
        self.init(builder)
    }

    private init(_ builder: Builder) {
        pairs = builder.pairs
        partner = builder.partner
    }

    /// Pairs brackets as tokens come: an opener waits, and a closer pairs
    /// with the last waiting opener when it is that opener's closer.
    private struct Builder {
        var pairs: [(open: SourceRange, close: SourceRange)] = []
        var partner: [SourceOffset: SourceRange] = [:]
        var open: [(token: Token, closer: Symbol)] = []

        mutating func add(_ token: Token) {
            guard case .symbol(let symbol) = token.kind else { return }
            if let closer = BracketPairs.closer(of: symbol) {
                open.append((token, closer))
            } else if let last = open.last, last.closer == symbol {
                open.removeLast()
                pairs.append((last.token.range, token.range))
                partner[last.token.range.start] = token.range
                partner[token.range.start] = last.token.range
            }
        }
    }

    /// The bracket that pairs with the one at `offset`, if one is there.
    func partner(of offset: SourceOffset) -> SourceRange? {
        partner[offset]
    }

    /// The pair around a caret at `offset`: the bracket just after it, else
    /// the one just before, as editors highlight. Both brackets' ranges.
    func pair(atCaret offset: SourceOffset, in source: SourceText) -> (SourceRange, SourceRange)? {
        if let other = partner[offset], let here = SourceRange(start: offset, end: SourceOffset(utf8: offset.utf8 + 1)) {
            return (here, other)
        }
        let before = SourceOffset(utf8: offset.utf8 - 1)
        guard offset.utf8 > 0, let other = partner[before], let here = SourceRange(start: before, end: offset) else { return nil }
        return (here, other)
    }
}
