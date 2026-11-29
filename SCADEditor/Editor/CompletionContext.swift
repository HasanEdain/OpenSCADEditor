import Foundation

/// Where the caret is, for completion, from the live tokens: what can be
/// written there (`place`), and the part of a name already typed before the
/// caret, which a completion replaces. Inside an unclosed `(` or `[` the
/// caret is in an expression; at the top level or inside `{ }` the token
/// before the name decides.
nonisolated struct CompletionContext: Hashable, Sendable {

    let place: CompletionPlace
    /// The name typed so far, up to the caret; empty when none is.
    let word: String
    /// Where it starts: UTF-8, to ask the visible names (`VisibleScopes`), and UTF-16 for the text view.
    let wordStart: SourceOffset
    let wordRange: NSRange

    /// The context at `caret` (UTF-16) in the text `tokens` are of; `nil`
    /// when `caret` isn't in it.
    static func at(_ caret: Int, in tokens: LiveTokens) -> CompletionContext? {
        let source = tokens.source
        guard let offset = source.offset(utf16: caret) else { return nil }
        let before = tokens.tokens(overlapping: max(0, offset.utf8 - 1) ..< offset.utf8)
        let wordToken = before.last.flatMap { isWord($0.kind) && $0.range.start < offset ? $0 : nil }
        let start = wordToken?.range.start ?? offset
        let word = SourceRange(start: start, end: offset).map(source.string(in:)) ?? ""
        let wordUTF16 = source.utf16Offset(of: start) ?? caret
        let touchesNumber = before.last.map { $0.kind == .number && $0.range.end == offset } ?? false
        let firstWord = wordToken == nil ? before.endIndex : before.endIndex - 1
        let place = touchesNumber ? .none : place(at: offset, word: word, firstWordIndex: firstWord, in: tokens)
        return CompletionContext(place: place, word: word, wordStart: start,
                                 wordRange: NSRange(location: wordUTF16, length: caret - wordUTF16))
    }

    private static func isWord(_ kind: TokenKind) -> Bool {
        switch kind {
        case .identifier, .specialVariable, .keyword: true
        default: false
        }
    }

    private static func place(at offset: SourceOffset, word: String, firstWordIndex index: Int,
                              in tokens: LiveTokens) -> CompletionPlace {
        if tokens.isInStringOrComment(at: offset.utf8) { return .none }
        if let first = word.first, first.isNumber { return .none }
        if word.hasPrefix("$") { return .dollar }
        let previous = significant(before: index, in: tokens)
        switch previous.map({ tokens.tokens[$0].kind }) {
        case .keyword(.module), .keyword(.function), .symbol(.dot): return .none
        case .symbol(.less):
            // A path being typed after `use <` or `include <`.
            let head = previous.flatMap { significant(before: $0, in: tokens) }.map { tokens.tokens[$0].kind }
            if head == .keyword(.use) || head == .keyword(.include) { return .none }
        default: break
        }
        if let opener = unclosedOpener(before: index, in: tokens), opener != .symbol(.openBrace) { return .expression }
        return startsStatement(after: previous, in: tokens) ? .statement : .expression
    }

    /// Whether a statement starts after the token at `index` (`nil`: the file's start).
    private static func startsStatement(after index: Int?, in tokens: LiveTokens) -> Bool {
        guard let index else { return true }
        switch tokens.tokens[index].kind {
        case .symbol(.semicolon), .symbol(.openBrace), .symbol(.closeBrace), .symbol(.hash), .keyword(.else), .importPath:
            return true
        case .symbol(.closeParen):
            // What the brackets follow decides: a module's header, or a call,
            // `if`, `for` or `let` where a statement starts, is followed by
            // one; `let(…)` or `f(…)` in an expression isn't.
            guard let open = matchingOpenParen(of: index, in: tokens),
                  let head = significant(before: open, in: tokens) else { return false }
            let beforeHead = significant(before: head, in: tokens)
            if let beforeHead, tokens.tokens[beforeHead].kind == .keyword(.module) { return true }
            return startsStatement(after: beforeHead, in: tokens)
        case .symbol(.bang), .symbol(.star), .symbol(.percent):
            // A modifier where a statement starts; else an operator.
            return startsStatement(after: significant(before: index, in: tokens), in: tokens)
        default:
            return false
        }
    }

    /// The `(` the `)` at `index` closes.
    private static func matchingOpenParen(of index: Int, in tokens: LiveTokens) -> Int? {
        var depth = 0
        for candidate in stride(from: index - 1, through: 0, by: -1) {
            switch tokens.tokens[candidate].kind {
            case .symbol(.closeParen): depth += 1
            case .symbol(.openParen):
                if depth == 0 { return candidate }
                depth -= 1
            default: break
            }
        }
        return nil
    }

    private static func significant(before index: Int, in tokens: LiveTokens) -> Int? {
        tokens.tokens[..<min(index, tokens.tokens.count)].lastIndex { !$0.kind.isTrivia }
    }

    /// The innermost bracket open before the token at `index`.
    private static func unclosedOpener(before index: Int, in tokens: LiveTokens) -> TokenKind? {
        var depth = 0
        for token in tokens.tokens[..<min(index, tokens.tokens.count)].reversed() {
            switch token.kind {
            case .symbol(.closeParen), .symbol(.closeBracket), .symbol(.closeBrace):
                depth += 1
            case .symbol(.openParen), .symbol(.openBracket), .symbol(.openBrace):
                if depth == 0 { return token.kind }
                depth -= 1
            default:
                break
            }
        }
        return nil
    }
}
