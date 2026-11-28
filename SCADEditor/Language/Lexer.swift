import Foundation

/// Splits source text into tokens, keeping every byte: the tokens, end to
/// end, are the source. The rules follow what OpenSCAD 2026.10.31 accepts
/// (checked against it; see ARCHITECTURE): a number and a name are matched at
/// the same place and the longer wins, a number winning a tie; reserved words
/// become keywords; and the `<path>` after `use` or `include` is one token.
nonisolated struct Lexer {

    static func tokens(in source: SourceText) -> [Token] {
        var lexer = Lexer(bytes: source.bytes, start: 0, lastSignificant: nil)
        return lexer.run { _, _ in false }
    }

    /// The tokens from `start`, a token boundary, lexed as they follow
    /// `lastSignificant`, until `stop` says so after a token: it is given
    /// where the next token would start and the last significant kind so
    /// far, the lexer's whole state there. Live tokens resume here.
    static func tokens(in source: SourceText, from start: Int, after lastSignificant: TokenKind?,
                       until stop: (Int, TokenKind?) -> Bool) -> [Token] {
        var lexer = Lexer(bytes: source.bytes, start: start, lastSignificant: lastSignificant)
        return lexer.run(until: stop)
    }

    let bytes: [UInt8]
    var index: Int
    /// The last token that wasn't trivia, which decides whether `<` opens a path.
    private var lastSignificant: TokenKind?

    private init(bytes: [UInt8], start: Int, lastSignificant: TokenKind?) {
        self.bytes = bytes
        index = start
        self.lastSignificant = lastSignificant
    }

    private mutating func run(until stop: (Int, TokenKind?) -> Bool) -> [Token] {
        var tokens: [Token] = []
        while index < bytes.count {
            let start = index
            let kind = next()
            // Every rule consumes at least one byte, so the loop always advances.
            guard let range = SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: index)) else { break }
            tokens.append(Token(kind: kind, range: range))
            if !kind.isTrivia { lastSignificant = kind }
            if stop(index, lastSignificant) { break }
        }
        return tokens
    }

    private mutating func next() -> TokenKind {
        let byte = bytes[index]
        if Self.isWhitespace(byte) {
            while index < bytes.count, Self.isWhitespace(bytes[index]) { index += 1 }
            return .whitespace
        }
        if byte == Byte.slash, peek(1) == Byte.slash { return lineComment() }
        if byte == Byte.slash, peek(1) == Byte.star { return blockComment() }
        if byte == Byte.quote { return string() }
        if byte == Byte.less, lastSignificant == .keyword(.use) || lastSignificant == .keyword(.include),
           let path = importPath() {
            return path
        }
        if byte == Byte.dollar {
            index += 1
            index += identifierLength(at: index)
            return .specialVariable
        }
        if let word = numberOrName() { return word }
        if let symbol = symbol() { return .symbol(symbol) }
        index += SourceText.sequenceLength(byte)
        return .unknown
    }

    private mutating func lineComment() -> TokenKind {
        while index < bytes.count, bytes[index] != SourceText.newline { index += 1 }
        return .lineComment
    }

    private mutating func blockComment() -> TokenKind {
        index += 2
        while index < bytes.count {
            if bytes[index] == Byte.star, peek(1) == Byte.slash {
                index += 2
                return .blockComment
            }
            index += 1
        }
        return .unterminatedComment
    }

    private mutating func string() -> TokenKind {
        index += 1
        while index < bytes.count {
            switch bytes[index] {
            case Byte.quote:
                index += 1
                return .string
            case Byte.backslash where index + 1 < bytes.count:
                index += 1 + SourceText.sequenceLength(bytes[index + 1])
            default:
                index += 1
            }
        }
        return .unterminatedString
    }

    /// `<…>` on one line; `nil` (leaving `<` as a symbol) if it isn't closed.
    private mutating func importPath() -> TokenKind? {
        var end = index + 1
        while end < bytes.count, bytes[end] != Byte.greater, bytes[end] != SourceText.newline { end += 1 }
        guard end < bytes.count, bytes[end] == Byte.greater else { return nil }
        index = end + 1
        return .importPath
    }

    /// The symbol starting here, its two-byte form tried before its
    /// one-byte prefix, found by its first byte without making anything.
    private mutating func symbol() -> Symbol? {
        let next = peek(1)
        for candidate in Symbol.startingWith[Int(bytes[index])] {
            guard let second = candidate.second else {
                index += 1
                return candidate.symbol
            }
            if next == second {
                index += 2
                return candidate.symbol
            }
        }
        return nil
    }

    func peek(_ distance: Int) -> UInt8? {
        index + distance < bytes.count ? bytes[index + distance] : nil
    }

    static func isWhitespace(_ byte: UInt8) -> Bool {
        byte == Byte.space || byte == Byte.tab || byte == SourceText.newline || byte == SourceText.carriageReturn
    }
}
