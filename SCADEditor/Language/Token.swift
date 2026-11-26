import Foundation

/// One token: its kind and the source it covers.
nonisolated struct Token: Hashable, Sendable {
    let kind: TokenKind
    let range: SourceRange
}
