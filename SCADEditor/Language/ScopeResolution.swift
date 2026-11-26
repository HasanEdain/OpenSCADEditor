import Foundation

/// Every definition and use of a name in a file, each use resolved as
/// OpenSCAD 2026.10.31 resolves it (see ARCHITECTURE → Scope).
nonisolated struct ScopeResolution: Sendable {

    let bindings: [Binding]
    let uses: [NameUse]
    /// For each variable binding that wins its scope (its name's last
    /// assignment there), every assignment to that name in the scope, in order.
    let assignmentGroups: [FileRange: [FileRange]]

    init(_ tree: SyntaxTree) {
        var resolver = ScopeResolver(source: tree.source)
        resolver.resolveFile(tree.root)
        bindings = resolver.bindings
        uses = resolver.uses
        assignmentGroups = resolver.assignmentGroups
    }

    /// The definition whose name is at `location`.
    func binding(at location: FileRange) -> Binding? {
        bindings.first { $0.location == location }
    }

    /// Every use that resolves to the definition at `location`.
    func uses(of location: FileRange) -> [NameUse] {
        uses.filter { $0.resolution == .binding(location) }
    }
}
