import Foundation

nonisolated extension LiveTokens {

    /// These tokens with `analysis`'s name styles, bracket pairs and
    /// statements spanning lines, if it
    /// analysed this very text; unchanged otherwise (an analysis of other
    /// text says nothing about these offsets).
    func named(by analysis: DocumentAnalysis) -> LiveTokens {
        guard analysis.source.bytes == source.bytes else { return self }
        var names = [HighlightStyle?](repeating: nil, count: tokens.count)
        var index = 0
        for span in analysis.highlights.spans where Self.isName(span.style) {
            while index < tokens.count, tokens[index].range.start < span.range.start { index += 1 }
            if index < tokens.count, tokens[index].range == span.range { names[index] = span.style }
        }
        return LiveTokens(source: source, tokens: tokens, names: names, pairs: analysis.pairs,
                          statements: analysis.statements)
    }

    /// The styles only scope resolution can give a token.
    private static func isName(_ style: HighlightStyle) -> Bool {
        style == .module || style == .function || style == .builtin
    }
}
