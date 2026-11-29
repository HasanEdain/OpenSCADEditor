import AppKit

/// Refactor › Inline, or Inline in the context menu on a variable: the
/// variable's value put in place of each use and its assignment removed at
/// once, as one undo step (`InlinePlan`), while the analysis is of the text
/// shown; a refusal shows its reason in the note popover jumps use.
extension SourceTextCoordinator {

    /// Inlines the variable at `location` (UTF-16), or at the caret for `nil`.
    func inline(at location: Int? = nil) {
        guard let textView, let analysis, analysis.source.text == document.text else {
            RenameLog.refused("the file changed since it was analysed")
            return
        }
        let source = analysis.source
        let at = location ?? textView.selectedRange().location
        guard let offset = source.offset(utf16: at) else {
            RenameLog.refused("the place isn't in the text analysed")
            return
        }
        switch InlinePlan.make(at: offset, in: analysis.resolution, source: source) {
        case .success(let plan):
            apply(plan, from: source)
        case .failure(let refusal):
            showDefinitionNote(refusal.message, at: NSRange(location: at, length: 0))
        }
    }

    /// Makes `plan`'s edits as one undo step, the first pasted value
    /// selected after; nothing if the text changed since `source` was analysed.
    @discardableResult
    func apply(_ plan: InlinePlan, from source: SourceText) -> Bool {
        let edits = plan.edits
        let ranges = edits.compactMap { source.utf16Range(of: $0.range) }
        guard source.text == document.text, ranges.count == edits.count else {
            RenameLog.refused("the file changed since the inline was worked out")
            return false
        }
        // Where the first pasted value lands: past the edits before it.
        let first = plan.replacements.first.flatMap { replacement -> NSRange? in
            guard let range = source.utf16Range(of: replacement.range) else { return nil }
            let before = zip(edits, ranges).filter { $0.0.range.end <= replacement.range.start }
            let shift = before.reduce(0) { $0 + ($1.0.text as NSString).length - $1.1.length }
            return NSRange(location: range.location + shift, length: (replacement.text as NSString).length)
        }
        return replace(ranges, with: edits.map(\.text), actionName: Self.inlineActionName) { selection in
            first ?? NSRange(location: min(selection.location, ranges.first?.location ?? 0), length: 0)
        }
    }

    static let inlineActionName = "Inline"

    /// Whether the name at `location` (UTF-16) is a variable's, assigned or used, for the context menu.
    func isVariable(at location: Int) -> Bool {
        guard let analysis, analysis.source.text == document.text,
              let offset = analysis.source.offset(utf16: location) else { return false }
        let resolution = analysis.resolution, file = resolution.file
        return resolution.bindings.contains {
            $0.location.file == file && $0.namespace == .variable && $0.nameRange.start <= offset && offset <= $0.nameRange.end
        } || resolution.uses.contains {
            $0.location.file == file && $0.namespace == .variable && $0.range.start <= offset && offset <= $0.range.end
        }
    }
}
