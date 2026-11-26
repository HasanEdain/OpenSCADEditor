import Foundation

/// What a syntax node is. The tree is generic: a node is a kind and its
/// children, and typed views read the nodes of each kind.
nonisolated enum SyntaxKind: Hashable, Sendable {
    /// The whole file.
    case sourceFile
    /// Source the parser couldn't make sense of; it still holds every token.
    case error

    // Statements
    case emptyStatement
    case assignment
    case moduleDefinition, functionDefinition
    case parameterList, parameter
    case block
    case moduleCall
    case argumentList, argument
    case ifStatement, elseClause
    case forStatement, letStatement, assertStatement, echoStatement
    case useStatement, includeStatement
    /// `!`, `#`, `%` or `*` before a statement.
    case modifier

    // Expressions
    case literal
    case name
    case parenthesized
    case vector
    case range
    case index, member
    case call
    case unary, binary, conditional
    case letExpression, assertExpression, echoExpression
    case functionLiteral

    // List comprehensions
    case comprehensionFor, comprehensionCFor, comprehensionIf, comprehensionEach, comprehensionLet
}
