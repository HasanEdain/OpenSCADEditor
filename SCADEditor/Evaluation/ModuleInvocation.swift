import Foundation

/// One call of a user-defined module, as its body's `children()` sees it:
/// the statements written as its children and the frame they were written
/// in, which they run in.
nonisolated struct ModuleInvocation {
    let name: String
    /// The child statements, bare blocks opened up and includes spliced in,
    /// assignments and `*` statements included: the assignments run with
    /// whichever children run.
    let statements: [ScopedStatement]
    let callSite: EvaluationFrame

    /// The children `children()` and `$children` count: every statement
    /// that instantiates something, so not an assignment, an empty
    /// statement, or one disabled with `*`.
    var instantiations: [ScopedStatement] {
        statements.filter { scoped in
            let statement = scoped.node
            switch statement.kind {
            case .assignment, .emptyStatement, .functionDefinition, .moduleDefinition,
                 .useStatement, .includeStatement, .error:
                return false
            case .modifier:
                return !Self.isDisabled(statement)
            default:
                return true
            }
        }
    }

    /// Whether `statement` is a `*` modifier, which drops it entirely.
    static func isDisabled(_ statement: SyntaxNode) -> Bool {
        statement.kind == .modifier && statement.significantTokens.first?.kind == .symbol(.star)
    }
}
