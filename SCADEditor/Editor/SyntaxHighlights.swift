import Foundation

/// Every colored stretch of a file, in source order, from its tree and its
/// scope resolution. Plain names and punctuation have no span.
nonisolated struct SyntaxHighlights: Sendable {

    let spans: [HighlightSpan]

    init(_ tree: SyntaxTree, resolution: ScopeResolution) {
        let names = Self.nameStyles(resolution, in: tree.source.file)
        spans = tree.root.tokens.compactMap { token in
            Self.style(of: token, names: names).map { HighlightSpan(range: token.range, style: $0) }
        }
    }

    /// The spans that overlap `range`, found by binary search.
    func spans(overlapping range: SourceRange) -> ArraySlice<HighlightSpan> {
        var low = 0, high = spans.count
        while low < high {
            let middle = (low + high) / 2
            if spans[middle].range.end <= range.start { low = middle + 1 } else { high = middle }
        }
        var end = low
        while end < spans.count, spans[end].range.start < range.end { end += 1 }
        return spans[low ..< end]
    }

    private static func style(of token: Token, names: [SourceRange: HighlightStyle]) -> HighlightStyle? {
        switch token.kind {
        case .lineComment, .blockComment, .unterminatedComment: .comment
        case .string, .unterminatedString, .importPath: .string
        case .number: .number
        case .keyword: .keyword
        case .specialVariable: .specialVariable
        case .identifier: names[token.range]
        case .unknown: .error
        default: nil
        }
    }

    /// Each module and function name in `file`, defined or called, and each
    /// built-in.
    private static func nameStyles(_ resolution: ScopeResolution, in file: SourceFileID) -> [SourceRange: HighlightStyle] {
        var styles: [SourceRange: HighlightStyle] = [:]
        for binding in resolution.bindings where binding.location.file == file {
            switch binding.namespace {
            case .module: styles[binding.nameRange] = .module
            case .function: styles[binding.nameRange] = .function
            case .variable: break
            }
        }
        for use in resolution.uses where use.location.file == file {
            switch (use.namespace, use.resolution) {
            case (.module, .binding): styles[use.range] = .module
            case (.function, .binding): styles[use.range] = .function
            case (.module, .unresolved) where BuiltinNames.modules.contains(use.name),
                 (.function, .unresolved) where BuiltinNames.functions.contains(use.name):
                styles[use.range] = .builtin
            default: break
            }
        }
        return styles
    }
}
