import Foundation

nonisolated extension ChildGrouping {

    /// The built-in modules that don't union their children: `difference`
    /// and `intersection` take the first apart from the rest, `minkowski`
    /// sums them in turn, and `intersection_for` intersects every statement
    /// of every pass (its body isn't unioned per pass; measured on
    /// 2026.10.31). Several of their children made one call's would become
    /// one child, which OpenSCAD's `.csg` shows as a `group()`.
    static let separatingModules: Set<String> = ["difference", "intersection", "minkowski", BuiltinNames.loopModule]

    /// The most module bodies read to decide one treatment; past it, a
    /// module (a recursive one, say) is taken to treat its children apart.
    static let deepestModuleReading = 16

    /// How `container`, a module call in `file`, treats its children: a
    /// built-in as `separatingModules` says; a module of the document or a
    /// library by whether its body reads `$children`, calls `children` with
    /// an index, or under `lazy-union` passes all its children where
    /// grouping them would change the model; a module whose body can't be
    /// seen as separating them.
    static func treatment(of container: SyntaxNode, file: SourceFileID, in resolution: ScopeResolution,
                          depth: Int = 0) -> Treatment {
        guard let callee = container.callee,
              let use = resolution.uses.first(where: {
                  $0.namespace == .module && $0.location == FileRange(file: file, range: callee.range)
              }) else { return .unions }
        switch use.resolution {
        case .binding(let module):
            guard depth < deepestModuleReading, let tree = resolution.trees[module.file] else { return .separates(use.name) }
            let apart = readsChildrenApart(definedAt: module, in: resolution, tree: tree, depth: depth + 1)
            return apart ? .separates(use.name) : .unions
        case .dynamic:
            return .separates(use.name)
        case .unresolved:
            guard BuiltinNames.modules.contains(use.name) else { return .separates(use.name) }
            if use.name == "difference" { return .difference }
            return separatingModules.contains(use.name) ? .separates(use.name) : .unions
        }
    }

    /// The definition of the module named at `name` in `tree`: the
    /// smallest module definition holding its name.
    static func definition(at name: FileRange, in tree: SyntaxTree) -> SyntaxNode? {
        var body: SyntaxNode?
        tree.root.walk { node in
            if node.kind == .moduleDefinition, node.range.start <= name.range.start, name.range.end <= node.range.end,
               body.map({ node.range.length < $0.range.length }) ?? true { body = node }
        }
        return body
    }

    /// Whether the module defined at `name` reads `$children`, calls
    /// `children` with an argument, or under `lazy-union` calls it without
    /// one where its children, grouped, would change the model.
    private static func readsChildrenApart(definedAt name: FileRange, in resolution: ScopeResolution, tree: SyntaxTree,
                                           depth: Int) -> Bool {
        guard let body = definition(at: name, in: tree) else { return true }
        let inside = { (use: NameUse) in
            use.location.file == name.file && body.range.start <= use.range.start && use.range.end <= body.range.end
        }
        if resolution.uses.contains(where: { $0.name == BuiltinNames.childrenVariable && inside($0) }) { return true }
        let lazyUnion = resolution.features.contains(lazyUnionFeature)
        var apart = false
        body.walk { node in
            guard !apart, node.kind == .moduleCall, let callee = node.callee,
                  resolution.uses.contains(where: { $0.name == BuiltinNames.childrenModule && $0.range == callee.range && inside($0) }),
                  let arguments = node.nodes.first(where: { $0.kind == .argumentList }) else { return }
            if arguments.nodes.contains(where: { $0.kind == .argument }) {
                apart = true
            } else if lazyUnion {
                apart = refusal(wrapping: [node], in: tree, resolution: resolution, depth: depth) != nil
            }
        }
        return apart
    }
}
