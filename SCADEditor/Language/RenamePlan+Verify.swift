import Foundation

nonisolated extension RenamePlan {

    /// Resolves the renamed text and finds the first use in the document
    /// whose meaning changed: one that meant a definition here must mean that
    /// definition still (where it moved to); one a caller sets must still be
    /// set by a caller; and one that meant nothing here, or another file's,
    /// must not come to mean a definition here.
    func firstChangedMeaning(in resolution: ScopeResolution, source: SourceText) -> RenameRefusal? {
        firstUnexpectedMeaning(in: resolution, source: source, changing: [], to: nil)
    }

    /// As `firstChangedMeaning`, except that the uses at `changing` (in the
    /// old text) must come to mean the definition at `target` (in the old
    /// text), where it moved to: the one rename that changes meaning.
    func firstUnexpectedMeaning(in resolution: ScopeResolution, source: SourceText, changing: Set<SourceRange>,
                                to target: FileRange?) -> RenameRefusal? {
        guard let first = ranges.first else { return nil }
        let oldLength = first.length
        let renamedText = SourceText(applied(to: source), file: source.file)
        let renamed = ScopeResolution(Parser.parse(renamedText))
        if let clash = clash(in: renamed, original: resolution, source: source, oldLength: oldLength) { return clash }
        let after = Dictionary(renamed.uses.map { ($0.range.start, $0) }) { first, _ in first }
        for use in resolution.uses where use.location.file == resolution.file {
            let moved = moved(use.range.start, oldNameLength: oldLength)
            let now = after[moved]?.resolution
            let expected: NameUse.Resolution? = if changing.contains(use.range), let target {
                .binding(FileRange(file: target.file, range: shifted(target.range, oldLength)))
            } else {
                switch use.resolution {
                case .binding(let to) where to.file == resolution.file:
                    .binding(FileRange(file: to.file, range: shifted(to.range, oldLength)))
                case .dynamic: .dynamic
                default: nil
                }
            }
            let changed = if let expected { now != expected } else { now.map(isHere) ?? false }
            if changed {
                let line = source.position(of: use.range.start)?.line ?? 0
                return .changesMeaning(name: ranges.contains(use.range) ? newName : use.name, line: line)
            }
        }
        return nil
    }

    /// Whether, after the rename, the new name where a renamed module,
    /// function or assignment is written means another definition there:
    /// one of that name already in the same scope, merged with it or winning over it.
    private func clash(in renamed: ScopeResolution, original: ScopeResolution, source: SourceText,
                       oldLength: Int) -> RenameRefusal? {
        let ours = Set(ranges.map { shifted($0, oldLength) })
        for range in ranges {
            guard let definition = original.binding(at: FileRange(file: original.file, range: range)),
                  definition.kind != .parameter else { continue }
            let at = shifted(range, oldLength)
            guard let visible = renamed.visibility.names(at: at.start)
                .first(where: { $0.name == newName && $0.namespace == definition.namespace }) else { continue }
            let grouped = renamed.assignmentGroups[visible.binding] ?? [visible.binding]
            if !grouped.allSatisfy({ ours.contains($0.range) }) || !ours.contains(visible.binding.range) {
                let other = grouped.first { !ours.contains($0.range) } ?? visible.binding
                let line = renamed.trees[other.file]?.source.position(of: other.range.start)?.line ?? 0
                return .alreadyDefined(name: newName, line: line)
            }
        }
        return nil
    }

    private func shifted(_ range: SourceRange, _ oldLength: Int) -> SourceRange {
        let start = moved(range.start, oldNameLength: oldLength)
        let length = ranges.contains(range) ? newName.utf8.count : range.length
        return SourceRange(start: start, end: SourceOffset(utf8: start.utf8 + length)) ?? SourceRange(emptyAt: start)
    }

    private func isHere(_ resolution: NameUse.Resolution) -> Bool {
        if case .binding = resolution { true } else { false }
    }
}
