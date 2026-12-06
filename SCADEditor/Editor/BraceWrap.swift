import Foundation

/// What typing `{` directly before a complete statement does: wraps that
/// statement in a block. The statement moves onto its own line, indented
/// one level, its later lines moved in too, a comment after it on its line
/// moving with it; `}` goes on a line after it at the caret line's
/// indentation, with any code that followed the statement on its line still
/// after it. The caret lands just after the `{`. The statement is the
/// outermost one starting exactly at the caret, as the parser reads it, and
/// it must be closed; anywhere else `{` pairs as `AutoClosing` says
/// (`ENGINEERING_LOCAL.md`: an insertion that follows from the key typed).
/// Offsets are UTF-16, as the text view's.
nonisolated struct BraceWrap: Equatable, Sendable {

    /// The text from the caret to the end of what's wrapped.
    let range: NSRange
    /// What replaces it, `{` first.
    let text: String
    /// Where the caret goes after.
    let caret: Int

    /// The wrap for `{` typed at `caret` in `tree`, one level being
    /// `indent`; `nil` where `{` doesn't start a complete statement.
    static func typing(at caret: Int, in tree: SyntaxTree, indent: String) -> BraceWrap? {
        let source = tree.source
        guard let start = source.offset(utf16: caret), let statement = outermostStatement(at: start, in: tree.root),
              statement.isClosed, let (range, text) = layout(from: start, to: statement.range.end, opening: "",
                                                              in: tree, indent: indent) else { return nil }
        return BraceWrap(range: range, text: text, caret: caret + 1)
    }

    /// The text from `start` to `end` (a statement's, or a run's) wrapped
    /// in a block opened by `opening` and `{`, as `typing` lays it out:
    /// the range replaced (UTF-16), past comments after `end` on its line,
    /// and its replacement, `opening` first.
    static func layout(from start: SourceOffset, to end: SourceOffset, opening: String, in tree: SyntaxTree,
                       indent: String) -> (range: NSRange, text: String)? {
        let source = tree.source
        guard let wrapped = SourceRange(start: start, end: endWithTrailingComments(after: end, in: tree)),
              let range = source.utf16Range(of: wrapped) else { return nil }
        let lineIndent = indentation(ofLineAt: start, in: source)
        let body = indented(wrapped, by: indent, in: tree)
        return (range, opening + "{\n" + lineIndent + indent + body + "\n" + lineIndent + "}")
    }

    /// The outermost statement whose first token starts at `offset`.
    private static func outermostStatement(at offset: SourceOffset, in root: SyntaxNode) -> SyntaxNode? {
        var found: SyntaxNode?
        root.walk { node in
            if found == nil, node.isStatement, !node.isMissing, node.range.start == offset { found = node }
        }
        return found
    }

    /// `end`, moved past the comments after it on its line, and the spaces
    /// between them; not past code, a line break, or a comment spanning lines.
    private static func endWithTrailingComments(after end: SourceOffset, in tree: SyntaxTree) -> SourceOffset {
        var result = end
        for token in tree.root.tokens where token.range.start >= end {
            let spansLines = tree.source.bytes[token.range.start.utf8 ..< token.range.end.utf8]
                .contains(SourceText.newline)
            guard !spansLines else { break }
            switch token.kind {
            case .whitespace: continue
            case .lineComment, .blockComment: result = token.range.end
            default: return result
            }
        }
        return result
    }

    /// The spaces and tabs starting the line `offset` is on.
    private static func indentation(ofLineAt offset: SourceOffset, in source: SourceText) -> String {
        let bytes = source.bytes
        var lineStart = offset.utf8
        while lineStart > 0, bytes[lineStart - 1] != SourceText.newline { lineStart -= 1 }
        var indentEnd = lineStart
        while indentEnd < bytes.count, bytes[indentEnd] == Byte.space || bytes[indentEnd] == Byte.tab { indentEnd += 1 }
        return String(decoding: bytes[lineStart ..< indentEnd], as: UTF8.self)
    }

    /// `range`'s text with `indent` before each of its later lines, except a
    /// blank one or one starting inside a string, which would change it.
    private static func indented(_ range: SourceRange, by indent: String, in tree: SyntaxTree) -> String {
        let bytes = tree.source.bytes
        let strings = tree.root.tokens.filter { $0.kind == .string || $0.kind == .unterminatedString }.map(\.range)
        var result = "", pieceStart = range.start.utf8
        for index in range.start.utf8 ..< range.end.utf8 where bytes[index] == SourceText.newline {
            let lineStart = index + 1
            result += String(decoding: bytes[pieceStart ..< lineStart], as: UTF8.self)
            pieceStart = lineStart
            let inString = strings.contains { $0.start.utf8 < lineStart && lineStart < $0.end.utf8 }
            if !inString, !isBlank(lineAt: lineStart, before: range.end.utf8, in: bytes) { result += indent }
        }
        return result + String(decoding: bytes[pieceStart ..< range.end.utf8], as: UTF8.self)
    }

    /// Whether the line from `lineStart` holds only spaces before its end.
    private static func isBlank(lineAt lineStart: Int, before limit: Int, in bytes: [UInt8]) -> Bool {
        var index = lineStart
        while index < limit, bytes[index] != SourceText.newline {
            guard bytes[index] == Byte.space || bytes[index] == Byte.tab || bytes[index] == SourceText.carriageReturn else {
                return false
            }
            index += 1
        }
        return true
    }
}
