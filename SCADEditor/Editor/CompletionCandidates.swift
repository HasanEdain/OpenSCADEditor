import Foundation

/// The names the completion list offers for a context: those visible at
/// the name's start in the namespaces its place allows, and OpenSCAD's
/// built-ins for them, matched by the start of the name ignoring case;
/// yours first, then built-ins, each alphabetical. A name of yours hides a
/// built-in of the same name, as it does when OpenSCAD runs. A gated
/// built-in is offered while the analysis follows its feature.
nonisolated enum CompletionCandidates {

    static func items(for context: CompletionContext, analysis: DocumentAnalysis?, current: SourceText) -> [CompletionItem] {
        let namespaces = namespaces(for: context.place)
        guard !namespaces.isEmpty else { return [] }
        var items: [CompletionItem] = []
        if let analysis, let visible = visibleNames(at: context.wordStart, in: analysis, current: current) {
            items += visible.filter { namespaces.contains($0.namespace) && fits($0.name, context) }.map {
                CompletionItem(name: $0.name, namespace: $0.namespace, isBuiltin: false,
                               origin: origin(of: $0.binding, in: analysis.resolution), definition: $0.binding)
            }
        }
        let yours = Set(items.map(\.id))
        let features = analysis?.resolution.features ?? []
        let builtins = builtins(for: context.place, features: features).filter { fits($0.name, context) && !yours.contains($0.id) }
        return sorted(items) + sorted(builtins)
    }

    /// The names visible at `offset` of `current` as `analysis` saw them,
    /// while the text up to there is still the text analysed; `nil` once
    /// an edit before it makes the analysis's offsets wrong.
    static func visibleNames(at offset: SourceOffset, in analysis: DocumentAnalysis, current: SourceText) -> [VisibleName]? {
        guard analysis.isCurrent(upTo: offset, in: current) else { return nil }
        return analysis.resolution.visibility.names(at: offset)
    }

    static func namespaces(for place: CompletionPlace) -> Set<Namespace> {
        switch place {
        case .statement: [.module, .variable]
        case .expression: [.variable, .function]
        case .dollar: [.variable]
        case .none: []
        }
    }

    private static func builtins(for place: CompletionPlace, features: Set<String>) -> [CompletionItem] {
        func builtin(_ name: String, _ namespace: Namespace) -> CompletionItem {
            CompletionItem(name: name, namespace: namespace, isBuiltin: true, origin: nil, definition: nil)
        }
        switch place {
        case .statement:
            return BuiltinNames.modules.union(ExperimentalBuiltins.enabledModules(features)).map { builtin($0, .module) }
        case .expression:
            return BuiltinNames.functions.union(ExperimentalBuiltins.enabledFunctions(features)).map { builtin($0, .function) }
                + BuiltinNames.constants.keys.map { builtin($0, .variable) }
                + BuiltinNames.specialVariables.map { builtin($0, .variable) }
        case .dollar: return BuiltinNames.specialVariables.map { builtin($0, .variable) }
        case .none: return []
        }
    }

    /// Whether `name` starts with the word typed, ignoring case; a `$` word
    /// offers only `$` names.
    private static func fits(_ name: String, _ context: CompletionContext) -> Bool {
        guard context.place != .dollar || name.hasPrefix("$") else { return false }
        return matches(name, typed: context.word)
    }

    /// Whether `name` starts with `word`, ignoring case: how every list of names filters as you type.
    static func matches(_ name: String, typed word: String) -> Bool {
        name.lowercased().hasPrefix(word.lowercased())
    }

    /// Alphabetical, ignoring case.
    static func sorted(_ items: [CompletionItem]) -> [CompletionItem] {
        items.sorted { ($0.name.lowercased(), $0.name, "\($0.namespace)") < ($1.name.lowercased(), $1.name, "\($1.namespace)") }
    }

    /// Where `binding` is, for the list: `line 12` in the document, `lib.scad:3` in another file.
    static func origin(of binding: FileRange, in resolution: ScopeResolution) -> String? {
        guard let line = resolution.trees[binding.file]?.source.position(of: binding.range.start)?.line else { return nil }
        return binding.file == resolution.file ? "line \(line)" : "\(binding.file.name):\(line)"
    }
}
