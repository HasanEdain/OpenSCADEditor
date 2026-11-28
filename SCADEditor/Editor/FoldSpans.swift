import Foundation

/// The regions that fold, from the live tokens: every bracket pair (the
/// analysis's, or while typing the tokens' counted) and every block comment
/// with at least one line between its opening and closing lines. One span
/// per opening line, the one hiding the most. Lines are found from the
/// source's own line index, so a pair on one line costs two searches.
nonisolated enum FoldSpans {

    /// What may follow a closer on a closing line that folds away with it.
    static let trailingAllowed: Set<Character> = [";", ","]

    static func spans(tokens: LiveTokens, pairs: BracketPairs) -> [FoldSpan] {
        let source = tokens.source
        var byLine: [Int: FoldSpan] = [:]
        func add(open: SourceOffset, closer: SourceRange) {
            let opening = source.lineIndex(of: open), closingLine = source.lineIndex(of: closer.start)
            guard closingLine - opening >= 2 else { return }
            let closing = closingText(of: closingLine, closer: closer, in: source)
            let lastHidden = closing == nil ? closingLine - 1 : closingLine
            let hiddenStart = source.utf16Start(ofLine: opening + 1)
            let hiddenEnd = source.utf16Start(ofLine: lastHidden + 1)
            let span = FoldSpan(openingLineStart: source.utf16Start(ofLine: opening),
                                hidden: NSRange(location: hiddenStart, length: hiddenEnd - hiddenStart),
                                end: source.utf16Start(ofLine: closingLine + 1), closing: closing,
                                lineCount: lastHidden - opening)
            if let kept = byLine[opening], kept.hidden.length >= span.hidden.length { return }
            byLine[opening] = span
        }
        for pair in pairs.pairs { add(open: pair.open.start, closer: pair.close) }
        for token in tokens.tokens where token.kind == .blockComment {
            let end = token.range.end.utf8
            guard end - token.range.start.utf8 >= 4,
                  let closer = SourceRange(start: SourceOffset(utf8: end - 2), end: token.range.end) else { continue }
            add(open: token.range.start, closer: closer)
        }
        return byLine.values.sorted { $0.openingLineStart < $1.openingLineStart }
    }

    /// The closing line's text, trimmed, when it is the closer alone, with
    /// at most `;` or `,` after it; `nil` when other code shares the line.
    private static func closingText(of line: Int, closer: SourceRange, in source: SourceText) -> String? {
        guard let range = source.lineRange(line + 1), let before = SourceRange(start: range.start, end: closer.start),
              let after = SourceRange(start: closer.end, end: range.end) else { return nil }
        let rest = source.string(in: after).trimmingCharacters(in: .whitespacesAndNewlines)
        guard source.string(in: before).allSatisfy(\.isWhitespace), rest.allSatisfy(trailingAllowed.contains) else { return nil }
        return source.string(in: closer) + rest
    }
}
