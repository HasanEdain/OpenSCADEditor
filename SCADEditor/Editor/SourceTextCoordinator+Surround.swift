import AppKit
import SwiftUI

/// Refactor › Surround With… (`SurroundView`), or Surround With… in the
/// context menu: a popover at what it wraps (`SurroundTarget`) listing the
/// modules that take children, then the call and its block written through
/// the text view as one undo step (`SurroundPlan`), the call's placeholders
/// ready to fill, while the analysis is of the text shown.
extension SourceTextCoordinator {

    /// Opens the popover for the selection, or with none from `location`
    /// (UTF-16; the caret for `nil`).
    func showSurround(at location: Int?) {
        guard let textView, let analysis, analysis.source.text == document.text else {
            RenameLog.refused("the file changed since it was analysed")
            return
        }
        let resolution = analysis.resolution, source = analysis.source
        let selected = textView.selectedRange()
        let from = selected.length > 0 ? selected : NSRange(location: location ?? selected.location, length: 0)
        guard let range = source.range(utf16: from) else {
            RenameLog.refused("the selection isn't in the text analysed")
            return
        }
        let found = SurroundTarget.find(range, in: resolution)
        let start = (try? found.get())?.range.start ?? range.start
        let model = SurroundModel(found, source: source) { word in
            SurroundCandidates.items(matching: word, at: start, in: resolution)
        }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        model.commit = { [weak self, weak popover] item in
            popover?.close()
            if case .success(let target) = found { self?.surround(target, with: item, resolution: resolution) }
        }
        model.cancel = { [weak popover] in popover?.close() }
        surroundModel = model
        popover.host(SurroundView(model: model))
        let at = source.utf16Offset(of: start) ?? from.location
        let anchor = textView.revealedPopoverAnchor(for: NSRange(location: at, length: 0))
        if textView.window != nil { popover.show(relativeTo: anchor, of: textView, preferredEdge: .maxY) }
    }

    /// Wraps `target` in a call of `item` as one undo step, the call's first
    /// placeholder selected, or the caret after the `{`; nothing if the text
    /// changed since `resolution` was worked out.
    @discardableResult
    func surround(_ target: SurroundTarget, with item: CompletionItem, resolution: ScopeResolution) -> Bool {
        guard resolution.trees[resolution.file]?.source.text == document.text,
              let plan = SurroundPlan.make(wrapping: target, in: item, resolution: resolution, indent: indentUnit) else {
            RenameLog.refused("the file changed since the surround was worked out")
            return false
        }
        guard replace([plan.range], with: [plan.text], actionName: SurroundPlan.actionName,
                      selecting: { _ in NSRange(location: plan.caret, length: 0) }) else { return false }
        if !plan.call.placeholders.isEmpty { placeCall(plan.call, at: plan.range.location) }
        return true
    }
}
