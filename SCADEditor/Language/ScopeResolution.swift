import Foundation

/// Every definition and use of a name in a file, each use resolved as
/// OpenSCAD 2026.10.31 resolves it (see ARCHITECTURE → Scope).
nonisolated struct ScopeResolution: Sendable {

    let bindings: [Binding]
    let uses: [NameUse]
    /// For each variable binding that wins its scope (its name's last
    /// assignment there), every assignment to that name in the scope, in order.
    let assignmentGroups: [SourceRange: [SourceRange]]

    init(_ tree: SyntaxTree) {
        var resolver = ScopeResolver(source: tree.source)
        resolver.resolveFile(tree.root)
        bindings = resolver.bindings
        uses = resolver.uses
        assignmentGroups = resolver.assignmentGroups
    }

    /// The definition whose name is at `range`.
    func binding(at range: SourceRange) -> Binding? {
        bindings.first { $0.nameRange == range }
    }

    /// Every use that resolves to the definition at `range`.
    func uses(of range: SourceRange) -> [NameUse] {
        uses.filter { $0.resolution == .binding(range) }
    }
}
