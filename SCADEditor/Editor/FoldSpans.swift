import Foundation

/// The regions that fold, from the live tokens: every bracket pair (the
/// analysis's, or while typing the tokens' counted) and every block comment
/// with at least one line between its opening and closing lines. One span
/// per opening line, the one hiding the most.
nonisolated enum FoldSpans {

    static func spans(tokens: LiveTokens, pairs: BracketPairs) -> [FoldSpan] {
        let text = tokens.source.text as NSString
        var byLine: [Int: FoldSpan] = [:]
        func add(open: Int, close: Int) {
            guard close < text.length else { return }
            let opening = text.lineRange(for: NSRange(location: open, length: 0))
            let closing = text.lineRange(for: NSRange(location: close, length: 0))
            let hiddenStart = NSMaxRange(opening)
            guard hiddenStart < closing.location else { return }
            let span = FoldSpan(openingLineStart: opening.location,
                                hidden: NSRange(location: hiddenStart, length: closing.location - hiddenStart),
                                end: NSMaxRange(closing))
            if let kept = byLine[opening.location], kept.hidden.length >= span.hidden.length { return }
            byLine[opening.location] = span
        }
        for pair in pairs.pairs {
            guard let open = tokens.source.utf16Range(of: pair.open)?.location,
                  let close = tokens.source.utf16Range(of: pair.close)?.location else { continue }
            add(open: open, close: close)
        }
        for token in tokens.tokens where token.kind == .blockComment {
            guard let range = tokens.source.utf16Range(of: token.range), range.length > 0 else { continue }
            add(open: range.location, close: NSMaxRange(range) - 1)
        }
        return byLine.values.sorted { $0.openingLineStart < $1.openingLineStart }
    }
}
