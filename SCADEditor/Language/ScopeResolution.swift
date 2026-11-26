import Foundation

/// Every definition and use of a name in a document and the files it uses
/// and includes, each use resolved as OpenSCAD 2026.10.31 resolves it (see
/// ARCHITECTURE → Scope).
nonisolated struct ScopeResolution: Sendable {

    /// The document.
    let file: SourceFileID
    let bindings: [Binding]
    let uses: [NameUse]
    /// The uses in the document and the files it includes, not in files it
    /// uses: only these are reported when unknown.
    let documentUses: [NameUse]
    /// For each variable binding that wins its scope (its name's last
    /// assignment there), every assignment to that name in the scope, in order.
    let assignmentGroups: [FileRange: [FileRange]]
    /// Every `use` and `include`, in every file read, and what came of it.
    let references: [FileReference]
    /// The document's tree and every file read.
    let trees: [SourceFileID: SyntaxTree]

    /// Resolves `tree`, reading the files it uses and includes through
    /// `loader`; without one, their names are unknown and may exist.
    init(_ tree: SyntaxTree, loader: (any SourceLoader)? = nil) {
        var resolver = ScopeResolver(source: tree.source, loader: loader)
        resolver.resolveFile(tree)
        file = tree.source.file
        // A file included twice is resolved twice, to the same places.
        bindings = resolver.bindings.uniqued()
        uses = resolver.uses.uniqued()
        documentUses = resolver.documentUses.uniqued()
        assignmentGroups = resolver.assignmentGroups
        references = resolver.references.uniqued()
        trees = resolver.trees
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
