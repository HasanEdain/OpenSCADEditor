import AppKit
import SwiftUI

/// Refactor › Extract… (`ExtractView`), or Extract… in the context menu: a
/// popover at the selection asking for the new module's or function's
/// name, then the definition and the call made through the text view as one
/// undo step (`ExtractPlan`), while the analysis is of the text shown.
extension SourceTextCoordinator {

    /// Opens the popover for the selection.
    func showExtract() {
        guard let textView, let analysis, analysis.source.text == document.text else {
            RenameLog.refused("the file changed since it was analysed")
            return
        }
        let resolution = analysis.resolution, source = analysis.source
        let selected = textView.selectedRange()
        guard let start = source.offset(utf16: selected.location), let end = source.offset(utf16: NSMaxRange(selected)),
              let range = SourceRange(start: start, end: end) else {
            RenameLog.refused("the selection isn't in the text analysed")
            return
        }
        let kind = ExtractSelection.find(range, in: analysis.tree)?.kind
        let model = ExtractModel(kind: kind, name: Self.suggestedName(for: kind, in: resolution)) { name in
            ExtractPlan.make(selecting: range, named: name, in: resolution, source: source)
        }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        model.commit = { [weak self, weak popover] plan in
            popover?.close()
            self?.apply(plan, from: source)
        }
        model.cancel = { [weak popover] in popover?.close() }
        extractModel = model
        popover.contentViewController = NSHostingController(rootView: ExtractView(model: model))
        let anchor = textView.segmentRects(for: NSRange(location: selected.location, length: 0)).first
            ?? textView.firstRect(forCharacterRange: selected, actualRange: nil)
        if textView.window != nil { popover.show(relativeTo: anchor, of: textView, preferredEdge: .maxY) }
    }

    /// Inserts the definition and replaces the selection with the call, as
    /// one undo step, the call selected after; nothing if the text changed
    /// since `source` was analysed.
    @discardableResult
    func apply(_ plan: ExtractPlan, from source: SourceText) -> Bool {
        guard source.text == document.text,
              let definition = source.utf16Range(of: plan.definition.range),
              let call = source.utf16Range(of: plan.call.range) else {
            RenameLog.refused("the file changed since the extract was worked out")
            return false
        }
        let inserted = (plan.definition.text as NSString).length
        let callLength = (plan.call.text as NSString).length
        return replace([definition, call], with: [plan.definition.text, plan.call.text],
                       actionName: Self.extractActionName) { _ in
            NSRange(location: call.location + inserted, length: callLength)
        }
    }

    static let extractActionName = "Extract"

    /// `part` for statements, `value` for an expression, or the first `_1`,
    /// `_2` free if a definition has it.
    static func suggestedName(for kind: ExtractSelection.Kind?, in resolution: ScopeResolution) -> String {
        let base = kind == .expression ? "value" : "part"
        return resolution.bindings.contains { $0.name == base } ? RenamePlan.freeName(splitting: base, in: resolution) : base
    }
}
