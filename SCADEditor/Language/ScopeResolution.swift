import Foundation

/// Every definition and use of a name in a document and the files it uses
/// and includes, each use resolved as OpenSCAD 2026.10.31 resolves it (see
/// ARCHITECTURE → Scope).
nonisolated struct ScopeResolution: Sendable {

    /// The document.
    let file: SourceFileID
    let bindings: [Binding]
    let uses: [NameUse]
    /// For each variable binding that wins its scope (its name's last
    /// assignment there), every assignment to that name in the scope, in order.
    let assignmentGroups: [FileRange: [FileRange]]
    /// Every `use` and `include`, in every file read, and what came of it.
    let references: [FileReference]
    /// The document's tree and every file read.
    let trees: [SourceFileID: SyntaxTree]
    /// The file each `include` leads to, by its `<…>` token.
    let includeTargets: [FileRange: SourceFileID]
    /// Each used file's top-level functions and modules, by binding, and the
    /// used file defining them: evaluation runs them in that file's scope.
    let usedDefinitions: [FileRange: SourceFileID]
    /// The document's scopes, for the names visible at a place (`names(at:)`).
    let visibility: VisibleScopes
    /// The experimental features the editor follows for this document: a
    /// gated built-in (`ExperimentalBuiltins`) is known only when its
    /// feature is here, in its warnings and its evaluation alike.
    let features: Set<String>
    /// What read the files it uses and includes, which evaluation reads
    /// imported files through; `nil` reads none.
    let loader: (any SourceLoader)?
    /// Each binding by its location, so `binding(at:)` looks up.
    private let bindingsByLocation: [FileRange: Binding]

    /// Resolves `tree`, reading the files it uses and includes through
    /// `loader`; without one, their names are unknown and may exist. A used
    /// file's resolution is reused from `cache` while its files are unchanged.
    /// `features` are the experimental features to follow.
    init(_ tree: SyntaxTree, loader: (any SourceLoader)? = nil, cache: UsedFileCache? = nil,
         features: Set<String> = []) {
        var resolver = ScopeResolver(source: tree.source, loader: loader, cache: cache)
        resolver.resolveFile(tree)
        file = tree.source.file
        // A file included twice is resolved twice, to the same places.
        bindings = resolver.bindings.uniqued()
        uses = resolver.uses.uniqued()
        assignmentGroups = resolver.assignmentGroups
        references = resolver.references.uniqued()
        trees = resolver.trees
        includeTargets = resolver.includeTargets
        usedDefinitions = resolver.usedDefinitions
        visibility = VisibleScopes(file: tree.source.file, frames: resolver.frames, cutoffs: resolver.cutoffs)
        self.features = features
        self.loader = loader
        bindingsByLocation = Dictionary(bindings.map { ($0.location, $0) }) { first, _ in first }
    }

    /// The definition whose name is at `location`.
    func binding(at location: FileRange) -> Binding? {
        bindingsByLocation[location]
    }

    /// Every use that resolves to the definition at `location`.
    func uses(of location: FileRange) -> [NameUse] {
        uses.filter { $0.resolution == .binding(location) }
    }
}
