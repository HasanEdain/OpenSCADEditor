import Foundation

nonisolated extension InlinePlan {

    /// Resolves the inlined text and finds the first thing whose meaning
    /// changed. Each pasted value must parse as one expression of the
    /// value's kind where it went, and each name in it mean what it meant at
    /// the assignment: the same outside definition, or the same of its own
    /// (a `let` inside it) where the copy put it. Every other use must mean
    /// what it meant, where it moved to.
    func firstChangedMeaning(in resolution: ScopeResolution, source: SourceText, value: SyntaxNode, uses: [NameUse],
                             statement: SourceRange) -> InlineRefusal? {
        let tree = Parser.parse(SourceText(applied(to: source), file: source.file))
        let after = ScopeResolution(tree)
        let document = resolution.file
        let useAt = Dictionary(after.uses.map { ($0.range.start, $0) }) { first, _ in first }
        func line(_ offset: SourceOffset) -> Int { source.position(of: offset)?.line ?? 0 }
        func shifted(_ range: FileRange) -> FileRange {
            guard range.file == document,
                  let moved = SourceRange(start: moved(range.range.start), end: moved(range.range.end)) else { return range }
            return FileRange(file: range.file, range: moved)
        }
        func inside(_ inner: SourceRange, _ outer: SourceRange) -> Bool { outer.start <= inner.start && inner.end <= outer.end }
        let valueUses = resolution.uses.filter { $0.location.file == document && inside($0.range, value.range) }
            .sorted { $0.range.start < $1.range.start }
        let sortedUses = uses.sorted { $0.range.start < $1.range.start }
        for (edit, use) in zip(replacements, sortedUses) {
            let start = moved(edit.range.start).utf8 + (edit.text.utf8.count == self.value.utf8.count ? 0 : 1)
            guard let pasted = SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: start + self.value.utf8.count)) else {
                return .changesMeaning(name: name, line: line(use.range.start))
            }
            var whole = false
            tree.root.walk { if $0.range == pasted && $0.kind == value.kind { whole = true } }
            let copied = after.uses.filter { inside($0.range, pasted) }.sorted { $0.range.start < $1.range.start }
            guard whole, copied.count == valueUses.count else { return .changesMeaning(name: name, line: line(use.range.start)) }
            for (old, new) in zip(valueUses, copied) {
                let expected: NameUse.Resolution? = switch old.resolution {
                case .binding(let to) where inside(to.range, value.range):
                    SourceRange(start: SourceOffset(utf8: start + to.range.start.utf8 - value.range.start.utf8),
                                end: SourceOffset(utf8: start + to.range.end.utf8 - value.range.start.utf8))
                        .map { .binding(FileRange(file: document, range: $0)) }
                case .binding(let to): .binding(shifted(to))
                case .dynamic: .dynamic
                case .unresolved: nil
                }
                if old.name != new.name || !Self.matches(new.resolution, expected) {
                    return .changesMeaning(name: old.name, line: line(use.range.start))
                }
            }
        }
        let inlined = Set(uses.map(\.range))
        for use in resolution.uses where use.location.file == document && !inlined.contains(use.range) && !inside(use.range, statement) {
            let expected: NameUse.Resolution? = switch use.resolution {
            case .binding(let to): .binding(shifted(to))
            case .dynamic: .dynamic
            case .unresolved: nil
            }
            if !Self.matches(useAt[moved(use.range.start)]?.resolution, expected) {
                return .changesMeaning(name: use.name, line: line(use.range.start))
            }
        }
        return nil
    }

    /// A use resolving to `now` meets `expected`; with nothing expected, it must not have come to mean a definition.
    private static func matches(_ now: NameUse.Resolution?, _ expected: NameUse.Resolution?) -> Bool {
        if let expected { return now == expected }
        if case .binding = now { return false }
        return true
    }
}
