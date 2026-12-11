import Foundation

nonisolated extension ExtractPlan {

    /// The extract of `selection` (in the document) into a module or function named `name`.
    static func make(selecting selection: SourceRange, named name: String, in resolution: ScopeResolution,
                     source: SourceText) -> Result<ExtractPlan, ExtractRefusal> {
        guard let tree = resolution.trees[resolution.file],
              let found = ExtractSelection.find(selection, in: tree) else { return .failure(.notWhole) }
        let range = found.range
        let document = resolution.file
        func inside(_ other: SourceRange) -> Bool { range.start <= other.start && other.end <= range.end }
        if found.nodes.contains(where: definesSomething) { return .failure(.containsDefinition) }
        // The statements become one call, so one child of the call holding them.
        if found.kind == .statements, let refusal = ChildGrouping.refusal(wrapping: found.nodes, in: tree, resolution: resolution) {
            return .failure(.grouping(refusal))
        }
        let moved = resolution.uses.filter { $0.location.file == document && inside($0.range) }
        if moved.contains(where: { $0.name == "$children" || ($0.name == "children" && $0.namespace == .module) }) {
            return .failure(.usesChildren)
        }
        let defined = Set(resolution.bindings.filter { $0.location.file == document && inside($0.nameRange) }.map(\.location))
        if let escaping = escape(of: defined, inside: inside, in: resolution, source: source) { return .failure(escaping) }
        let kind: Binding.Kind = found.kind == .statements ? .module : .function
        if let refusal = refusal(of: name, as: kind, in: resolution, source: source) { return .failure(refusal) }
        let parameters: [Parameter]
        switch neededParameters(for: moved, defined: defined, in: resolution, tree: tree) {
        case .success(let found): parameters = found
        case .failure(let refusal): return .failure(refusal)
        }
        let insertion = lineStart(of: tree.root.nodes.first { $0.range.start <= range.start && range.end <= $0.range.end }?
            .range.start ?? range.start, in: source)
        let body = dedented(range, in: source)
        let definition = Edit(range: SourceRange(emptyAt: insertion),
                              text: definitionText(kind: found.kind, name: name, parameters: parameters, body: body))
        let call = Edit(range: range, text: name + argumentList(parameters) + (found.kind == .statements ? ";" : ""))
        let plan = ExtractPlan(kind: found.kind, name: name, parameters: parameters, definition: definition, call: call)
        if let changed = plan.firstChangedMeaning(in: resolution, source: source, moved: moved,
                                                  defined: defined, selection: range) {
            return .failure(changed)
        }
        return .success(plan)
    }

    private static func definesSomething(_ node: SyntaxNode) -> Bool {
        var found = false
        node.walk { if $0.kind == .moduleDefinition || $0.kind == .functionDefinition { found = true } }
        return found
    }

    /// A variable the selection assigns that is used, or assigned again, outside it.
    private static func escape(of defined: Set<FileRange>, inside: (SourceRange) -> Bool, in resolution: ScopeResolution,
                               source: SourceText) -> ExtractRefusal? {
        for use in resolution.uses where !inside(use.range) {
            guard case .binding(let to) = use.resolution, defined.contains(to) else { continue }
            return .assignsUsedLater(name: use.name, line: source.position(of: use.range.start)?.line ?? 0)
        }
        for group in resolution.assignmentGroups.values where group.contains(where: defined.contains) {
            if let outside = group.first(where: { !defined.contains($0) }), let binding = resolution.binding(at: outside) {
                return .assignsUsedLater(name: binding.name, line: source.position(of: outside.range.start)?.line ?? 0)
            }
        }
        return nil
    }

    /// Each variable the moved uses mean that the top level can't see, once,
    /// in order of first use; a module or function out of the top level's
    /// reach is refused.
    private static func neededParameters(for moved: [NameUse], defined: Set<FileRange>, in resolution: ScopeResolution,
                                   tree: SyntaxTree) -> Result<[Parameter], ExtractRefusal> {
        let top = resolution.visibility.regions.first { $0.parent == nil }
        let topLevel = Set((top?.variables.values.map(\.binding) ?? []) + (top?.functions.values.map { $0 } ?? [])
            + (top?.modules.values.map { $0 } ?? []))
        var parameters: [Parameter] = []
        for use in moved.sorted(by: { $0.range.start < $1.range.start }) {
            guard case .binding(let to) = use.resolution, !defined.contains(to), to.file == resolution.file,
                  !topLevel.contains(to), !use.name.hasPrefix("$") else { continue }
            guard use.namespace == .variable else { return .failure(.usesLocalDefinition(use.name)) }
            if parameters.contains(where: { $0.name == use.name }) { continue }
            parameters.append(Parameter(name: use.name, defaultText: constant(of: to, in: resolution, tree: tree),
                                        variable: to))
        }
        return .success(parameters)
    }

    private static func refusal(of name: String, as kind: Binding.Kind, in resolution: ScopeResolution,
                                source: SourceText) -> ExtractRefusal? {
        let tokens = Lexer.tokens(in: SourceText(name))
        guard tokens.count == 1, tokens[0].kind == .identifier, let first = name.first, !first.isNumber,
              !name.hasPrefix("$") else { return .notAName(name) }
        let builtin = kind == .module ? ExperimentalBuiltins.isModule(name, enabling: resolution.features)
                                      : ExperimentalBuiltins.isFunction(name, enabling: resolution.features)
        if builtin { return .hidesBuiltin(name) }
        let namespace: Namespace = kind == .module ? .module : .function
        if let other = resolution.bindings.first(where: { $0.name == name && $0.namespace == namespace }) {
            let line = resolution.trees[other.location.file]?.source.position(of: other.nameRange.start)?.line ?? 0
            return .alreadyDefined(name: name, line: line)
        }
        return nil
    }
}
