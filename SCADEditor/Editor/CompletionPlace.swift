import Foundation

/// What can be written where the caret is, for completion.
nonisolated enum CompletionPlace: Hashable, Sendable {
    /// Where a statement starts: a module call, or a variable to assign.
    case statement
    /// Inside an expression: a variable or a function.
    case expression
    /// After `$`: a `$` variable.
    case dollar
    /// Nothing to complete: a comment, a string, a number, a name being
    /// defined, or a member after `.`.
    case none
}
