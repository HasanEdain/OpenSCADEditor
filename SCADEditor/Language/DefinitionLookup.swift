import Foundation

/// The definition a use of a name means, as scope resolution resolved it:
/// the same answer rename uses.
nonisolated enum DefinitionLookup {

    /// The use of a name at `offset` (its ends included) in the document.
    static func use(at offset: SourceOffset, in resolution: ScopeResolution) -> NameUse? {
        resolution.uses.first { $0.location.file == resolution.file && $0.range.start <= offset && offset <= $0.range.end }
    }

    /// Where the use at `offset` leads; `nil` when no use of a name is there.
    static func target(at offset: SourceOffset, in resolution: ScopeResolution) -> DefinitionTarget? {
        guard let use = use(at: offset, in: resolution) else { return nil }
        switch use.resolution {
        case .binding(let location) where location.file == resolution.file:
            return .here(location.range)
        case .binding(let location):
            let kind = resolution.binding(at: location)?.kind ?? (use.namespace == .module ? .module : .function)
            let line = resolution.trees[location.file]?.source.position(of: location.range.start)?.line ?? 0
            return .elsewhere(name: use.name, kind: kind, file: location.file.path(from: resolution.file), line: line)
        case .dynamic:
            return .dynamic(name: use.name)
        case .unresolved:
            return isBuiltin(use.name, use.namespace) ? .builtin(name: use.name, namespace: use.namespace)
                                                      : .undefined(name: use.name)
        }
    }

    private static func isBuiltin(_ name: String, _ namespace: Namespace) -> Bool {
        switch namespace {
        case .module: BuiltinNames.modules.contains(name)
        case .function: BuiltinNames.functions.contains(name)
        case .variable: BuiltinNames.specialVariables.contains(name) || BuiltinNames.constants[name] != nil
        }
    }
}
