import Foundation

/// What a stretch of source is, for coloring: read from the parse tree and
/// scope resolution, never from a pattern of its own.
nonisolated enum HighlightStyle: Hashable, Sendable, CaseIterable {
    case comment
    case string
    case number
    case keyword
    case specialVariable
    /// A module the file defines, where it is defined or called.
    case module
    /// A function the file defines, where it is defined or called.
    case function
    /// A module or function OpenSCAD has built in.
    case builtin
    /// Source the lexer or parser couldn't accept.
    case error
}
