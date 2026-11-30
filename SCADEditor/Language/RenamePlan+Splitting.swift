import Foundation

nonisolated extension RenamePlan {

    /// The rename that splits a reassigned variable at `overwrite`, one of
    /// its later assignments: every assignment before it, and every use
    /// before it or in its own value, take `newName`, so they mean the
    /// earlier value again (`x = 1; x = x + 1;` becomes `x_1 = 1; x = x_1 + 1;`).
    /// It changes meaning by design, so it is proven to change exactly those
    /// uses: each must come to mean the last of the renamed assignments, and
    /// every other use must keep its meaning (`ENGINEERING_LOCAL.md`).
    static func splitting(at overwrite: FileRange, to newName: String, in resolution: ScopeResolution,
                          source: SourceText) -> Result<RenamePlan, RenameRefusal> {
        guard overwrite.file == resolution.file, let definition = resolution.binding(at: overwrite),
              let group = resolution.assignmentGroups.values.first(where: { $0.contains(overwrite) }),
              let index = group.firstIndex(of: overwrite), index > 0,
              let end = statementEnd(of: overwrite, in: resolution) else { return .failure(.notAnOverwrite) }
        if let refusal = refusal(of: newName, for: definition, in: resolution) { return .failure(refusal) }
        let earlier = Array(group[..<index])
        let members = Set(group)
        // Each use of the name up to the overwrite's end: before it, the
        // group's; in its own value, unknown to OpenSCAD or an outer one.
        let moving = resolution.uses.filter { use in
            guard use.name == definition.name, use.namespace == .variable, use.location.file == resolution.file,
                  use.range.end <= end else { return false }
            if case .binding(let to) = use.resolution, members.contains(to) { return true }
            return use.range.start > overwrite.range.end
        }
        if let outside = resolution.uses.first(where: {
            if case .binding(let to) = $0.resolution { members.contains(to) && $0.location.file != resolution.file } else { false }
        }) {
            return .failure(.usedElsewhere(file: outside.location.file.path(from: resolution.file)))
        }
        guard let value = earlier.last else { return .failure(.notAnOverwrite) }
        let lines = Set(moving.compactMap { source.position(of: $0.range.start)?.line }).sorted()
        let valueLine = source.position(of: value.range.start)?.line ?? 0
        let ranges = Set(earlier.map(\.range) + moving.map(\.range)).sorted { $0.start < $1.start }
        let plan = RenamePlan(newName: newName, ranges: ranges, change: MeaningChange(lines: lines, valueLine: valueLine))
        if let refused = plan.firstUnexpectedMeaning(in: resolution, source: source,
                                                     changing: Set(moving.map(\.range)), to: value) {
            return .failure(refused)
        }
        return .success(plan)
    }

    /// A name for the split-off assignments no definition in the file has:
    /// the name with `_1`, or the first higher number free.
    static func freeName(splitting name: String, in resolution: ScopeResolution) -> String {
        let taken = Set(resolution.bindings.map(\.name))
        let numbers = (1...).lazy.map { "\(name)_\($0)" }
        return numbers.first { !taken.contains($0) } ?? name
    }

    /// Where the assignment whose name is at `overwrite` ends, its `;` included.
    private static func statementEnd(of overwrite: FileRange, in resolution: ScopeResolution) -> SourceOffset? {
        var found: SourceRange?
        resolution.trees[overwrite.file]?.root.walk { node in
            guard node.kind == .assignment, node.range.start <= overwrite.range.start,
                  overwrite.range.end <= node.range.end else { return }
            if found.map({ node.range.length < $0.length }) ?? true { found = node.range }
        }
        return found?.end
    }
}
