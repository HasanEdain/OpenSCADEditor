import Foundation

extension ScopeResolution {

    /// Every variable in the document that hides one visible just outside
    /// its scope, in the order of the inner bindings. `$` variables are
    /// left out: they are scoped by call, so setting one inside is how a
    /// caller's value is changed, not a name hiding another.
    func shadows() -> [Shadow] {
        let scopes = visibility
        var found: [Shadow] = []
        for region in scopes.regions {
            guard let parent = region.parent else { continue }
            for (name, variable) in region.variables where !name.hasPrefix("$") {
                guard let inner = binding(at: variable.binding),
                      let outer = scopes.names(at: variable.binding.range.start, from: parent)
                          .first(where: { $0.namespace == .variable && $0.name == name }) else { continue }
                // From the inner name to its scope's end the name means the
                // inner binding, except where values read the outer one: a
                // `let`'s argument (`let(x = x + 1)`), or a parameter's default,
                // written before the module's body.
                let from = min(inner.nameRange.start, region.range.start)
                let readsOuter = uses.contains {
                    $0.name == name && $0.resolution == .binding(outer.binding)
                        && from <= $0.range.start && $0.range.end <= region.range.end
                }
                found.append(Shadow(inner: inner, outer: outer.binding, readsOuter: readsOuter))
            }
        }
        return found.sorted { $0.inner.nameRange.start < $1.inner.nameRange.start }
    }
}
