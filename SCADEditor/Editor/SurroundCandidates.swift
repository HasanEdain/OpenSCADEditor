import Foundation

/// The modules Surround With… offers: those in scope at the statement, the
/// document's and its libraries', whose body calls `children()`, then
/// OpenSCAD's that take children, but `echo`, `assert` (whose children
/// aren't geometry they shape) and `intersection_for` (whose arguments are
/// loop variables, not values to fill in), and the gated ones the
/// document's features enable (`roof`). Filtered and sorted as the
/// completion list is; a module of yours hides a built-in of its name.
nonisolated enum SurroundCandidates {

    static let leftOutBuiltins: Set<String> = ["echo", "assert", BuiltinNames.loopModule]

    /// The modules matching `word`, as they are seen at `offset` in `resolution`'s document.
    static func items(matching word: String, at offset: SourceOffset, in resolution: ScopeResolution) -> [CompletionItem] {
        let yours = resolution.visibility.names(at: offset).filter { name in
            name.namespace == .module && CompletionCandidates.matches(name.name, typed: word)
                && callsChildren(name.binding, in: resolution)
        }.map { name in
            CompletionItem(name: name.name, namespace: .module, isBuiltin: false,
                           origin: CompletionCandidates.origin(of: name.binding, in: resolution), definition: name.binding)
        }
        let taken = Set(yours.map(\.name))
        let gated = ExperimentalBuiltins.modulesTakingChildren.intersection(ExperimentalBuiltins.enabledModules(resolution.features))
        let builtins = BuiltinNames.modulesTakingChildren.union(gated).subtracting(leftOutBuiltins).filter {
            !taken.contains($0) && CompletionCandidates.matches($0, typed: word)
        }.map { CompletionItem(name: $0, namespace: .module, isBuiltin: true, origin: nil, definition: nil) }
        return CompletionCandidates.sorted(yours) + CompletionCandidates.sorted(builtins)
    }

    /// Whether the module defined at `binding` calls `children()` in its own
    /// body, not in a module defined inside it.
    static func callsChildren(_ binding: FileRange, in resolution: ScopeResolution) -> Bool {
        guard let tree = resolution.trees[binding.file],
              let definition = ChildGrouping.definition(at: binding, in: tree) else { return false }
        return calls(BuiltinNames.childrenModule, in: definition, source: tree.source)
    }

    private static func calls(_ name: String, in node: SyntaxNode, source: SourceText) -> Bool {
        node.nodes.contains { child in
            if child.kind == .moduleDefinition { return false }
            if child.kind == .moduleCall, let callee = child.callee, source.string(in: callee.range) == name { return true }
            return calls(name, in: child, source: source)
        }
    }
}
