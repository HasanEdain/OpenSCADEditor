import Foundation
import Observation

/// The rename popover's state: which definition (typed, with completion,
/// or the one at the caret), the new name, and what renaming would do.
@Observable
final class RenameModel {

    let candidates: [RenameCandidate]
    var typedName: String {
        didSet { if chosen?.name != typedName { chosen = Self.only(matching: typedName, in: candidates) } }
    }
    /// The definition to rename; `nil` until one is typed or picked.
    var chosen: RenameCandidate?
    var newName = ""
    /// Whether the popover has finished showing: it gives its first field the
    /// keyboard as it shows, so the view places its own focus only after.
    var hasShown = false
    /// Works out the rename of a candidate to a name, for the status line.
    @ObservationIgnored let plan: (RenameCandidate, String) -> Result<RenamePlan, RenameRefusal>
    @ObservationIgnored var commit: (RenamePlan) -> Void = { _ in }
    @ObservationIgnored var cancel: () -> Void = {}

    /// Whether the definition is fixed, so only the new name is asked for:
    /// renaming an overwritten assignment apart (`RenamePlan.splitting`).
    let isFixed: Bool

    /// The new name starts as `newName`, or the chosen definition's own.
    init(candidates: [RenameCandidate], chosen: RenameCandidate?, newName: String? = nil, isFixed: Bool = false,
         plan: @escaping (RenameCandidate, String) -> Result<RenamePlan, RenameRefusal>) {
        self.candidates = candidates
        self.chosen = chosen
        self.isFixed = isFixed
        self.plan = plan
        typedName = chosen?.name ?? ""
        self.newName = newName ?? chosen?.name ?? ""
    }

    /// Completions for the name typed.
    var suggestions: [RenameCandidate] { RenameCandidate.matching(typedName, in: candidates) }

    /// Definitions of exactly the name typed, when more than one: the popover asks which.
    var sameNamed: [RenameCandidate] {
        let exact = candidates.filter { $0.name == typedName }
        return exact.count > 1 ? exact : []
    }

    /// What renaming now would do: the plan, or why not; `nil` until a definition and a different name are given.
    var outcome: Result<RenamePlan, RenameRefusal>? {
        guard let chosen, !newName.isEmpty, newName != chosen.name else { return nil }
        return plan(chosen, newName)
    }

    /// Whether renaming now changes what uses mean, as renaming apart does.
    var changesMeaning: Bool {
        if case .success(let plan) = outcome { plan.change != nil } else { false }
    }

    func rename() {
        if case .success(let plan) = outcome { commit(plan) }
    }

    private static func only(matching name: String, in candidates: [RenameCandidate]) -> RenameCandidate? {
        let exact = candidates.filter { $0.name == name }
        return exact.count == 1 ? exact.first : nil
    }
}
