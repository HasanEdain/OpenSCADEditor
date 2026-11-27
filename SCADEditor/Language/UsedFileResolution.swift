import Foundation

/// A used file resolved in its own top-level scope: what it adds to the
/// file using it, everything its resolution found, and every load it made,
/// so a cached copy can be checked against the files as they are now.
nonisolated struct UsedFileResolution: Sendable {
    let file: SourceFileID
    /// Its own top-level functions and modules, which a `use` brings in.
    let functions: [String: FileRange]
    let modules: [String: FileRange]
    let bindings: [Binding]
    let uses: [NameUse]
    let assignmentGroups: [FileRange: [FileRange]]
    let parameters: [FileRange: [String: FileRange]]
    let references: [FileReference]
    let includeTargets: [FileRange: SourceFileID]
    /// Its own functions and modules, and those of the files it uses, by
    /// binding, and the used file defining each.
    let usedDefinitions: [FileRange: SourceFileID]
    let trees: [SourceFileID: SyntaxTree]
    /// Every load made, its own and its used and included files', by what
    /// it asked for.
    let loads: [LoadKey: LoadOutcome]
}
