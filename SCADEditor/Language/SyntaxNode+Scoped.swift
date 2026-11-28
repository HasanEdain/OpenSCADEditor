import Foundation

nonisolated extension SyntaxNode {

    /// Whether this statement, as another's child, runs as a scope of one in
    /// the frame it is in rather than as a call: an `include`, and, as a
    /// module's body (OpenSCAD 2026.10.31 accepts `module m() x = 1;`), an
    /// assignment or a definition, whose names belong to the module's scope.
    var runsAsScope: Bool {
        switch kind {
        case .includeStatement, .assignment, .functionDefinition, .moduleDefinition: true
        default: false
        }
    }
}
