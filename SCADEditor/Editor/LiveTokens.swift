import Foundation

/// A text's tokens, kept current as it is edited without lexing it all
/// again: the same lexer, resumed just before the edit and stopped once it
/// is back in step with the old tokens after it. A value, worked out off
/// the main actor (`LiveTokenizer`); what is lexed while typing, colored and
/// paired at once, before the analysis lands.
nonisolated struct LiveTokens: Sendable {

    /// How far the lexer may look past a token's end before deciding it:
    /// `1e` followed by `+3` becomes one number. Lexing resumes at the token
    /// holding the byte this far before the edit, so none is decided on stale
    /// bytes.
    static let lookBehind = 3

    let source: SourceText
    let tokens: [Token]

    init(_ source: SourceText) {
        self.source = source
        tokens = Lexer.tokens(in: source)
    }

    private init(source: SourceText, tokens: [Token]) {
        self.source = source
        self.tokens = tokens
    }

    /// The tokens of `new`, this text edited: those before the edit kept,
    /// those after it kept and moved, and only those between lexed again.
    func updated(to new: SourceText) -> LiveTokens {
        let edit = TextEdit(from: source.bytes, to: new.bytes)
        guard edit.changes else { return LiveTokens(source: new, tokens: tokens) }
        let restart = tokenIndex(holding: max(0, edit.start - Self.lookBehind))
        let resumeAt = tokens[safe: restart]?.range.start.utf8 ?? 0
        var resync: Int?
        let lexed = Lexer.tokens(in: new, from: resumeAt, after: lastSignificant(before: restart)) { next, last in
            guard next >= edit.newEnd, let old = tokenIndex(startingAt: next - edit.delta),
                  lastSignificant(before: old) == last else { return false }
            resync = old
            return true
        }
        let kept = resync.map { tokens[$0...].map { $0.moved(by: edit.delta) } } ?? []
        return LiveTokens(source: new, tokens: Array(tokens[..<restart]) + lexed + kept)
    }

    /// The tokens overlapping `range` (UTF-8 offsets), in order.
    func tokens(overlapping range: Range<Int>) -> ArraySlice<Token> {
        let first = firstIndex { $0.range.end.utf8 > range.lowerBound }
        let end = firstIndex { $0.range.start.utf8 >= range.upperBound }
        return tokens[first ..< max(first, end)]
    }

    // MARK: Finding tokens

    /// The index of the token holding byte `offset`; the last token's for an
    /// offset at or past the end, 0 when there are none.
    private func tokenIndex(holding offset: Int) -> Int {
        min(firstIndex { $0.range.end.utf8 > offset }, max(0, tokens.count - 1))
    }

    /// The index of the token starting exactly at `offset`, if one does.
    private func tokenIndex(startingAt offset: Int) -> Int? {
        let index = firstIndex { $0.range.start.utf8 >= offset }
        return tokens[safe: index]?.range.start.utf8 == offset ? index : nil
    }

    /// The last significant token's kind before the token at `index`: the
    /// lexer's state there.
    private func lastSignificant(before index: Int) -> TokenKind? {
        tokens[..<index].last { !$0.kind.isTrivia }?.kind
    }

    /// The first index whose token satisfies `isPast`, which must be false
    /// then true along the tokens; `tokens.count` if none does.
    private func firstIndex(where isPast: (Token) -> Bool) -> Int {
        var low = 0, high = tokens.count
        while low < high {
            let middle = (low + high) / 2
            if isPast(tokens[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
