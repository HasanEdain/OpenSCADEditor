import Foundation

/// One colored stretch of source.
nonisolated struct HighlightSpan: Hashable, Sendable {
    let range: SourceRange
    let style: HighlightStyle
}
