import Foundation

nonisolated extension HighlightStyle {

    /// The style a token's kind alone decides: what the live tokens color
    /// at once, before an analysis names anything. `nil` for a name (its
    /// style needs scope resolution) and for punctuation and spaces.
    init?(lexical kind: TokenKind) {
        switch kind {
        case .lineComment, .blockComment, .unterminatedComment: self = .comment
        case .string, .unterminatedString, .importPath: self = .string
        case .number: self = .number
        case .keyword: self = .keyword
        case .specialVariable: self = .specialVariable
        case .unknown: self = .error
        default: return nil
        }
    }
}
