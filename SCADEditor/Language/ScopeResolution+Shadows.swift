import Foundation

nonisolated extension ScopeResolution {

    /// Every variable in the document that hides one visible just outside
    /// its scope, in the order of the inner bindings. `$` variables are
    /// left out: they are scoped by call, so setting one inside is how a
    /// caller's value is changed, not a name hiding another.
    func shadows() -> [Shadow] {
        let scopes = visibility
        // Where each definition is used, so each shadow looks only at its outer binding's uses.
        let usesByBinding = Dictionary(grouping: uses.compactMap { use -> (FileRange, SourceRange)? in
            guard case .binding(let target) = use.resolution, use.location.file == file else { return nil }
            return (target, use.range)
        }, by: \.0).mapValues { $0.map(\.1) }
        var found: [Shadow] = []
        for region in scopes.regions {
            guard let parent = region.parent else { continue }
            for (name, variable) in region.variables where !name.hasPrefix("$") {
                guard let inner = binding(at: variable.binding),
                      let outer = scopes.variable(named: name, at: variable.binding.range.start, from: parent) else { continue }
                // From the inner name to its scope's end the name means the
                // inner binding, except where values read the outer one: a
                // `let`'s argument (`let(x = x + 1)`), or a parameter's default,
                // written before the module's body.
                let from = min(inner.nameRange.start, region.range.start)
                let readsOuter = usesByBinding[outer, default: []].contains {
                    from <= $0.start && $0.end <= region.range.end
                }
                found.append(Shadow(inner: inner, outer: outer, readsOuter: readsOuter))
            }
        }
        return found.sorted { $0.inner.nameRange.start < $1.inner.nameRange.start }
    }

    /// The shadows the editor notes: all but those whose own value reads
    /// the name they hide, which make the new value from the old on
    /// purpose (`Spikes/ShadowCount.md`).
    func notedShadows() -> [Shadow] {
        shadows().filter { !$0.readsOuter }
    }

    /// What a shadow's note says: the name, and the definition it hides,
    /// by line, and by file when that isn't the document.
    func note(for shadow: Shadow) -> String {
        let line = trees[shadow.outer.file]?.source.position(of: shadow.outer.range.start)?.line
        let hidden = binding(at: shadow.outer).map { Self.kindName($0.kind) } ?? "variable"
        let place = line.map { line in
            shadow.outer.file == file ? " on line \(line)" : " on line \(line) of \"\(shadow.outer.file.path(from: file))\""
        } ?? ""
        return "\"\(shadow.inner.name)\" hides the \(hidden)\(place)"
    }

    private static func kindName(_ kind: Binding.Kind) -> String {
        switch kind {
        case .parameter: "parameter"
        case .loopVariable: "loop variable"
        case .letVariable: "let variable"
        case .assignment, .function, .module: "variable"
        }
    }
}
