import Foundation

/// What a token is. Trivia (spaces and comments) is kept, so the tokens of a
/// file, end to end, are the file.
nonisolated enum TokenKind: Hashable, Sendable {
    case whitespace, lineComment, blockComment
    case number
    case string
    /// A name; it may start with a digit (`2abc`), which OpenSCAD deprecates.
    case identifier
    /// A `$` name such as `$fn`, or `$` alone.
    case specialVariable
    case keyword(Keyword)
    case symbol(Symbol)
    /// The `<path>` after `use` or `include`.
    case importPath
    /// A string or block comment that runs to the end of the file.
    case unterminatedString, unterminatedComment
    /// A character that starts no token, such as an emoji outside a string.
    case unknown

    var isTrivia: Bool {
        switch self {
        case .whitespace, .lineComment, .blockComment, .unterminatedComment: true
        default: false
        }
    }

    var isError: Bool {
        switch self {
        case .unterminatedString, .unterminatedComment, .unknown: true
        default: false
        }
    }
}
