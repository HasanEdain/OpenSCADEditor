import Foundation

/// Used files: each resolved in its own top-level scope by a resolver of
/// its own, so what it finds is a value (`UsedFileResolution`) that doesn't
/// depend on the file using it, and can be cached across analyses.
nonisolated extension ScopeResolver {

    /// A used file's resolution: adopted once per resolution, from the
    /// cache while every file it read is unchanged, else resolved now. A
    /// file already being resolved (a `use` cycle) gives nothing.
    mutating func usedFile(_ tree: SyntaxTree) -> UsedFileResolution? {
        let file = tree.source.file
        if let known = usedFiles[file] {
            loadOutcomes.merge(known.loads) { $1 }
            return known
        }
        guard !resolving.contains(file) else {
            isComplete = false
            return nil
        }
        let used: UsedFileResolution
        if let cached = cache?.resolution(of: file), isCurrent(cached) {
            cache?.noteReuse()
            used = cached
        } else {
            used = resolveUsedFile(tree)
        }
        adopt(used)
        usedFiles[file] = used
        return used
    }

    /// Resolves a used file with a resolver of its own, and caches the
    /// result unless a `use` cycle cut it short.
    private mutating func resolveUsedFile(_ tree: SyntaxTree) -> UsedFileResolution {
        var child = ScopeResolver(source: tree.source, loader: loader, cache: cache)
        child.resolving = resolving
        let root = child.resolveFile(tree)
        var definitions = child.usedDefinitions
        for location in Array(root.functions.values) + Array(root.modules.values) {
            definitions[location] = tree.source.file
        }
        let used = UsedFileResolution(
            file: tree.source.file, functions: root.functions, modules: root.modules,
            bindings: child.bindings, uses: child.uses, assignmentGroups: child.assignmentGroups,
            parameters: child.parameters, references: child.references,
            includeTargets: child.includeTargets, usedDefinitions: definitions, trees: child.trees,
            loads: child.loadOutcomes)
        if child.isComplete {
            cache?.store(used)
        } else {
            isComplete = false
        }
        return used
    }

    /// Whether every load a cached resolution made gives the same now: the
    /// same files at the same versions, so nothing it read has changed and
    /// no other file would be found instead.
    private mutating func isCurrent(_ used: UsedFileResolution) -> Bool {
        used.loads.allSatisfy { key, outcome in load(key).outcome == outcome }
    }

    /// Takes in everything a used file's resolution found.
    private mutating func adopt(_ used: UsedFileResolution) {
        bindings += used.bindings
        uses += used.uses
        references += used.references
        includeTargets.merge(used.includeTargets) { existing, _ in existing }
        usedDefinitions.merge(used.usedDefinitions) { existing, _ in existing }
        assignmentGroups.merge(used.assignmentGroups) { existing, _ in existing }
        parameters.merge(used.parameters) { existing, _ in existing }
        trees.merge(used.trees) { existing, _ in existing }
        loadOutcomes.merge(used.loads) { $1 }
    }
}
