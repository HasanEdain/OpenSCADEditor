import Foundation

/// A definition in the document that can be renamed, as the rename field
/// lists it: its name, what it is, and its line. A reassigned variable is
/// one candidate, its last assignment, since a rename renames them all.
nonisolated struct RenameCandidate: Hashable, Sendable, Identifiable {

    let name: String
    let kind: Binding.Kind
    let line: Int
    let location: FileRange

    var id: FileRange { location }

    /// What the list shows beside the name: `module · line 15`.
    var detail: String {
        let kind = switch kind {
        case .module: "module"
        case .function: "function"
        case .parameter: "parameter"
        case .assignment: "variable"
        case .loopVariable: "loop variable"
        case .letVariable: "let variable"
        }
        return "\(kind) · line \(line)"
    }

    /// Every definition in the document but `$` variables, in file order.
    static func all(in resolution: ScopeResolution) -> [RenameCandidate] {
        guard let source = resolution.trees[resolution.file]?.source else { return [] }
        let losing = Set(resolution.assignmentGroups.flatMap { winner, group in group.filter { $0 != winner } })
        return resolution.bindings
            .filter { $0.location.file == resolution.file && !$0.name.hasPrefix("$") && !losing.contains($0.location) }
            .sorted { $0.location.range.start < $1.location.range.start }
            .map { RenameCandidate(name: $0.name, kind: $0.kind, line: source.position(of: $0.nameRange.start)?.line ?? 0,
                                   location: $0.location) }
    }

    /// The candidates whose names start with `typed`, ignoring case.
    static func matching(_ typed: String, in candidates: [RenameCandidate]) -> [RenameCandidate] {
        candidates.filter { $0.name.lowercased().hasPrefix(typed.lowercased()) }
    }

    /// The candidate meant by the name at `offset` in the document: the
    /// definition written there, or the one a use there means.
    static func at(_ offset: SourceOffset, in resolution: ScopeResolution, among candidates: [RenameCandidate]) -> RenameCandidate? {
        let target: FileRange? = if let binding = resolution.bindings.first(where: {
            $0.location.file == resolution.file && $0.nameRange.start <= offset && offset <= $0.nameRange.end
        }) {
            binding.location
        } else if let use = DefinitionLookup.use(at: offset, in: resolution), case .binding(let to) = use.resolution {
            to
        } else {
            nil
        }
        guard let target else { return nil }
        let group = resolution.assignmentGroups.values.first { $0.contains(target) } ?? [target]
        return candidates.first { group.contains($0.location) }
    }
}
