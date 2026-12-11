import Foundation

/// A rename of one definition in the document: every place its name is
/// written (each assignment of a reassigned variable, every use, a
/// parameter's named arguments), or why it can't be made. A rename is
/// proven to keep the file's meaning by making it on a copy and resolving
/// that again: every use in the document must still mean what it meant.
nonisolated struct RenamePlan: Equatable, Sendable {

    let newName: String
    /// The names to replace, in order, in the document.
    let ranges: [SourceRange]
    /// For the one rename that changes meaning (`splitting`), what changes; `nil` for every other.
    let change: MeaningChange?

    init(newName: String, ranges: [SourceRange], change: MeaningChange? = nil) {
        self.newName = newName
        self.ranges = ranges
        self.change = change
    }

    /// The rename of the definition at `binding` (in the document) to `newName`.
    static func make(renaming binding: FileRange, to newName: String, in resolution: ScopeResolution,
                     source: SourceText) -> Result<RenamePlan, RenameRefusal> {
        guard let definition = resolution.binding(at: binding), binding.file == resolution.file else {
            return .failure(.usedElsewhere(file: binding.file.path(from: resolution.file)))
        }
        if let refusal = refusal(of: newName, for: definition, in: resolution) { return .failure(refusal) }
        let group = Set(resolution.assignmentGroups.values.first { $0.contains(binding) } ?? [binding])
        let renamed = resolution.uses.filter { if case .binding(let to) = $0.resolution { group.contains(to) } else { false } }
        if let outside = renamed.first(where: { $0.location.file != resolution.file }) {
            return .failure(.usedElsewhere(file: outside.location.file.path(from: resolution.file)))
        }
        let ranges = Set(group.map(\.range) + renamed.map(\.range)).sorted { $0.start < $1.start }
        let plan = RenamePlan(newName: newName, ranges: ranges)
        if let changed = plan.firstChangedMeaning(in: resolution, source: source) { return .failure(changed) }
        return .success(plan)
    }

    /// The document's text with the rename made.
    func applied(to source: SourceText) -> String {
        var bytes = source.bytes
        for range in ranges.reversed() {
            bytes.replaceSubrange(range.start.utf8 ..< range.end.utf8, with: Array(newName.utf8))
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Where `offset` of the old text is in the renamed text.
    func moved(_ offset: SourceOffset, oldNameLength: Int) -> SourceOffset {
        let before = ranges.count { $0.end <= offset }
        return SourceOffset(utf8: offset.utf8 + before * (newName.utf8.count - oldNameLength))
    }

    static func refusal(of newName: String, for definition: Binding, in resolution: ScopeResolution) -> RenameRefusal? {
        if definition.name.hasPrefix("$") { return .dollarVariable(definition.name) }
        if newName == definition.name { return .sameName }
        let tokens = Lexer.tokens(in: SourceText(newName))
        guard tokens.count == 1, tokens[0].kind == .identifier, let first = newName.first, !first.isNumber else {
            return .notAName(newName)
        }
        let builtin = switch definition.namespace {
        case .module: ExperimentalBuiltins.isModule(newName, enabling: resolution.features)
        case .function: ExperimentalBuiltins.isFunction(newName, enabling: resolution.features)
        case .variable: BuiltinNames.constants[newName] != nil
        }
        if builtin { return .hidesBuiltin(newName) }
        if let other = resolution.bindings.first(where: {
            $0.name == newName && $0.namespace == definition.namespace && $0.location.file != resolution.file
        }) {
            return .definedElsewhere(name: newName, file: other.location.file.path(from: resolution.file))
        }
        return nil
    }
}
