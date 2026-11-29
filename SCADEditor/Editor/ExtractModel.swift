import Foundation
import Observation

/// The extract popover's state: the name typed, and what extracting under
/// it would do, or why it can't (`ExtractPlan`).
@Observable
final class ExtractModel {

    /// What the selection would become; `nil` when it isn't whole statements or one whole expression.
    let kind: ExtractSelection.Kind?
    var name: String
    /// Whether the popover has finished showing, so the view can place its focus after it.
    var hasShown = false
    @ObservationIgnored let plan: (String) -> Result<ExtractPlan, ExtractRefusal>
    @ObservationIgnored var commit: (ExtractPlan) -> Void = { _ in }
    @ObservationIgnored var cancel: () -> Void = {}

    init(kind: ExtractSelection.Kind?, name: String, plan: @escaping (String) -> Result<ExtractPlan, ExtractRefusal>) {
        self.kind = kind
        self.name = name
        self.plan = plan
    }

    /// The plan under the name typed, or why not.
    var outcome: Result<ExtractPlan, ExtractRefusal> { plan(name) }

    /// What the popover says: the definition it would make, or the refusal.
    var status: String {
        switch outcome {
        case .success(let plan):
            let what = plan.kind == .statements ? "module" : "function"
            return "Makes the \(what) `\(plan.name)\(ExtractPlan.parameterList(plan.parameters))`"
        case .failure(let refusal): return refusal.message
        }
    }

    var isRefused: Bool {
        if case .failure = outcome { true } else { false }
    }

    func extract() {
        if case .success(let plan) = outcome { commit(plan) }
    }
}
