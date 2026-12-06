import Foundation

nonisolated extension ChildGrouping {

    /// The built-in modules that don't union their children: `difference`
    /// and `intersection` take the first apart from the rest, `minkowski`
    /// sums them in turn. Several of their children made one call's would
    /// become one child, which OpenSCAD's `.csg` shows as a `group()`.
    static let separatingModules: Set<String> = ["difference", "intersection", "minkowski"]

    /// How `container`, a module call, treats its children: a built-in as
    /// `separatingModules` says; a module of the document or a library by
    /// whether its body reads `$children` or calls `children` with an index;
    /// a module whose body can't be seen as separating them.
    static func treatment(of container: SyntaxNode, in resolution: ScopeResolution) -> Treatment {
        guard let callee = container.callee,
              let use = resolution.uses.first(where: {
                  $0.namespace == .module && $0.location.file == resolution.file && $0.range == callee.range
              }) else { return .unions }
        switch use.resolution {
        case .binding(let module):
            guard let tree = resolution.trees[module.file] else { return .separates(use.name) }
            return readsChildrenApart(definedAt: module, in: resolution, tree: tree) ? .separates(use.name) : .unions
        case .dynamic:
            return .separates(use.name)
        case .unresolved:
            guard BuiltinNames.modules.contains(use.name) else { return .separates(use.name) }
            if use.name == "difference" { return .difference }
            return separatingModules.contains(use.name) ? .separates(use.name) : .unions
        }
    }

    /// The name of `container`, the module call holding several selected
    /// statements, when it treats its children apart, so they can't become
    /// one call: one of `separatingModules`, a module of the document that
    /// reads `$children` or calls `children` with an index, or one the
    /// document doesn't define, whose body can't be seen. `nil` when it
    /// unions them. Extract's rule until it takes `refusal(wrapping:)`.
    static func separator(of container: SyntaxNode, in resolution: ScopeResolution, tree: SyntaxTree) -> String? {
        guard let callee = container.callee,
              let use = resolution.uses.first(where: { $0.namespace == .module && $0.range == callee.range }) else { return nil }
        switch use.resolution {
        case .binding(let module) where module.file == resolution.file:
            return readsChildrenApart(definedAt: module, in: resolution, tree: tree) ? use.name : nil
        case .binding, .dynamic:
            return use.name
        case .unresolved:
            if BuiltinNames.modules.contains(use.name) { return separatingModules.contains(use.name) ? use.name : nil }
            return use.name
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

    /// Whether the module defined at `name` reads `$children`, or calls `children` with an argument.
    private static func readsChildrenApart(definedAt name: FileRange, in resolution: ScopeResolution, tree: SyntaxTree) -> Bool {
        guard let body = definition(at: name, in: tree) else { return true }
        let inside = { (use: NameUse) in
            use.location.file == name.file && body.range.start <= use.range.start && use.range.end <= body.range.end
        }
        if resolution.uses.contains(where: { $0.name == BuiltinNames.childrenVariable && inside($0) }) { return true }
        var indexed = false
        body.walk { node in
            guard node.kind == .moduleCall, let callee = node.callee,
                  resolution.uses.contains(where: { $0.name == BuiltinNames.childrenModule && $0.range == callee.range && inside($0) }),
                  let arguments = node.nodes.first(where: { $0.kind == .argumentList }) else { return }
            if arguments.nodes.contains(where: { $0.kind == .argument }) { indexed = true }
        }
        return indexed
    }
}
