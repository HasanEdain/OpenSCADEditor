import Foundation

nonisolated extension ExtractPlan {

    /// The built-in modules that don't union their children: `difference`
    /// and `intersection` take the first apart from the rest, `minkowski`
    /// sums them in turn. Several of their children made one call's would
    /// become one child, which OpenSCAD's `.csg` shows as a `group()`.
    static let separatingModules: Set<String> = ["difference", "intersection", "minkowski"]

    /// The name of `container`, the module call holding several selected
    /// statements, when it treats its children apart, so they can't become
    /// one call: one of `separatingModules`, a module of the document that
    /// reads `$children` or calls `children` with an index, or one the
    /// document doesn't define, whose body can't be seen. `nil` when it unions them.
    static func separatesChildren(_ container: SyntaxNode, in resolution: ScopeResolution, tree: SyntaxTree) -> String? {
        guard let callee = container.significantTokens.first(where: { $0.kind == .identifier }),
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

    /// Whether the module defined at `name` reads `$children`, or calls `children` with an argument.
    private static func readsChildrenApart(definedAt name: FileRange, in resolution: ScopeResolution, tree: SyntaxTree) -> Bool {
        var body: SyntaxNode?
        tree.root.walk { node in
            if node.kind == .moduleDefinition, node.range.start <= name.range.start, name.range.end <= node.range.end,
               body.map({ node.range.length < $0.range.length }) ?? true { body = node }
        }
        guard let body else { return true }
        let inside = { (range: SourceRange) in body.range.start <= range.start && range.end <= body.range.end }
        if resolution.uses.contains(where: { $0.name == "$children" && inside($0.range) }) { return true }
        var indexed = false
        body.walk { node in
            guard node.kind == .moduleCall,
                  let callee = node.significantTokens.first(where: { $0.kind == .identifier }),
                  resolution.uses.contains(where: { $0.name == "children" && $0.range == callee.range }),
                  let arguments = node.nodes.first(where: { $0.kind == .argumentList }) else { return }
            if arguments.nodes.contains(where: { $0.kind == .argument }) { indexed = true }
        }
        return indexed
    }
}
