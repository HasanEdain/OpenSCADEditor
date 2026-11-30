import Foundation

nonisolated extension ExtractPlan {

    /// Resolves the extracted text and finds the first use whose meaning
    /// changed. A moved use (`moved`, in order) must mean, in the new
    /// definition, its parameter, the moved definition it meant (`defined`,
    /// in order), or the same outside definition; a `$` variable must come
    /// from the caller. A use outside the selection must mean what it meant,
    /// where it moved to. The call must mean the new definition, and pass
    /// each parameter the variable it stands for.
    func firstChangedMeaning(in resolution: ScopeResolution, source: SourceText, moved: [NameUse],
                             defined: Set<FileRange>, selection: SourceRange) -> ExtractRefusal? {
        let after = ScopeResolution(Parser.parse(SourceText(applied(to: source), file: source.file)))
        let document = resolution.file
        let inserted = definition.text.utf8.count, insertion = definition.range.start.utf8
        let callDelta = call.text.utf8.count - selection.length
        func shifted(_ offset: SourceOffset) -> SourceOffset {
            if offset.utf8 < insertion { return offset }
            return SourceOffset(utf8: offset.utf8 + inserted + (offset >= selection.end ? callDelta : 0))
        }
        func shifted(_ range: FileRange) -> FileRange {
            guard range.file == document,
                  let moved = SourceRange(start: shifted(range.range.start), end: shifted(range.range.end)) else { return range }
            return FileRange(file: range.file, range: moved)
        }
        func refusal(_ use: NameUse) -> ExtractRefusal {
            .changesMeaning(name: use.name, line: source.position(of: use.range.start)?.line ?? 0)
        }
        let body = insertion ..< insertion + inserted
        let inBody = { (range: SourceRange) in body.contains(range.start.utf8) }
        let namespace: Namespace = kind == .statements ? .module : .function
        let selectionLine = source.position(of: selection.start)?.line ?? 0
        // The new definition must be there, where it was inserted.
        guard let made = after.bindings.first(where: { $0.name == name && $0.namespace == namespace && inBody($0.nameRange) }) else {
            return .changesMeaning(name: name, line: selectionLine)
        }
        let first = moved.first
        let parameterBindings = Dictionary(after.bindings.filter { $0.kind == .parameter && inBody($0.nameRange) }
            .map { ($0.name, $0.location) }) { first, _ in first }
        let movedAfter = after.bindings.filter { inBody($0.nameRange) && $0.kind != .parameter && $0.location != made.location }
            .sorted { $0.nameRange.start < $1.nameRange.start }.map(\.location)
        let definedBefore = defined.sorted { $0.range.start < $1.range.start }
        let usesAfter = after.uses.filter { inBody($0.range) }.sorted { $0.range.start < $1.range.start }
        let usesBefore = moved.sorted { $0.range.start < $1.range.start }
        guard movedAfter.count == definedBefore.count, usesAfter.count == usesBefore.count else {
            return first.map(refusal) ?? .changesMeaning(name: name, line: selectionLine)
        }
        let movedTo = Dictionary(zip(definedBefore, movedAfter).map { ($0, $1) }) { first, _ in first }
        for (old, new) in zip(usesBefore, usesAfter) {
            let expected: NameUse.Resolution? = switch old.resolution {
            case .binding(let to) where movedTo[to] != nil: movedTo[to].map { .binding($0) }
            case .binding(let to) where parameters.contains(where: { $0.variable == to }):
                // Its parameter, which must be there: without it the use would mean nothing.
                .binding(parameterBindings[old.name] ?? made.location)
            case .binding where old.name.hasPrefix("$") && new.resolution == .dynamic: .dynamic
            case .binding(let to): .binding(shifted(to))
            case .dynamic: .dynamic
            case .unresolved: nil
            }
            if old.name != new.name || !matches(new.resolution, expected) { return refusal(old) }
        }
        let useAt = Dictionary(after.uses.map { ($0.range.start, $0) }) { first, _ in first }
        for use in resolution.uses where use.location.file == document && !(selection.start <= use.range.start && use.range.end <= selection.end) {
            let expected: NameUse.Resolution? = switch use.resolution {
            case .binding(let to): .binding(shifted(to))
            case .dynamic: .dynamic
            case .unresolved: nil
            }
            if !matches(useAt[shifted(use.range.start)]?.resolution, expected) { return refusal(use) }
        }
        return callRefusal(useAt, made: made.location, callStart: shifted(selection.start), shifted: shifted, line: selectionLine)
    }

    /// The call must mean the new definition, and each parameter's argument the variable it stands for.
    private func callRefusal(_ after: [SourceOffset: NameUse], made: FileRange, callStart: SourceOffset,
                             shifted: (FileRange) -> FileRange, line: Int) -> ExtractRefusal? {
        guard after[callStart]?.resolution == .binding(made) else { return .changesMeaning(name: name, line: line) }
        let callUses = after.values.filter { callStart <= $0.range.start && $0.range.start.utf8 < callStart.utf8 + call.text.utf8.count }
        for parameter in parameters where !callUses.contains(where: {
            $0.name == parameter.name && $0.resolution == .binding(shifted(parameter.variable))
        }) {
            return .changesMeaning(name: parameter.name, line: line)
        }
        return nil
    }

    /// A use resolving to `now` meets `expected`; with nothing expected, it must not have come to mean a definition.
    private func matches(_ now: NameUse.Resolution?, _ expected: NameUse.Resolution?) -> Bool {
        if let expected { return now == expected }
        if case .binding = now { return false }
        return true
    }
}
