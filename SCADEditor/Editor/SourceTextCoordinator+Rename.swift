import AppKit
import SwiftUI

/// Refactor › Rename Symbol… (`RenameView`), or Rename Symbol… in the context menu: a
/// popover at the caret, the definition at the caret (or at the name
/// right-clicked) already chosen; any of the file's definitions
/// can be typed instead, with completion. Renaming replaces every place the
/// name is written through the text view, as one undo step, while the
/// analysis is of the text shown.
extension SourceTextCoordinator: NSPopoverDelegate {

    /// Opens the popover for the name at `location` (UTF-16), or at the caret for `nil`.
    func showRename(at location: Int? = nil) {
        guard let textView, let analysis, analysis.source.text == document.text else {
            RenameLog.refused("the file changed since it was analysed")
            return
        }
        let resolution = analysis.resolution, source = analysis.source
        let candidates = RenameCandidate.all(in: resolution)
        let caret = source.offset(utf16: location ?? textView.selectedRange().location)
        let chosen = caret.flatMap { RenameCandidate.at($0, in: resolution, among: candidates) }
        let model = RenameModel(candidates: candidates, chosen: chosen) { candidate, newName in
            RenamePlan.make(renaming: candidate.location, to: newName, in: resolution, source: source)
        }
        present(model, from: source)
    }

    /// Opens the popover renaming the variable apart at the overwrite whose
    /// name is at `location` (UTF-16): its earlier assignments and their uses
    /// take a new name, shown with what changes meaning (`RenamePlan.splitting`).
    func showRenameApart(at location: Int) {
        guard let analysis, analysis.source.text == document.text else {
            RenameLog.refused("the file changed since it was analysed")
            return
        }
        let resolution = analysis.resolution, source = analysis.source
        guard let offset = source.offset(utf16: location),
              let overwrite = resolution.bindings.first(where: {
                  $0.location.file == resolution.file && $0.kind == .assignment && $0.nameRange.start == offset
              }),
              let line = source.position(of: offset)?.line else {
            RenameLog.refused("no assignment at the overwrite")
            return
        }
        // The popover opens at the overwrite, wherever the caret was.
        if let name = source.utf16Range(of: overwrite.nameRange) { textView?.setSelectedRange(name) }
        let candidate = RenameCandidate(name: overwrite.name, kind: .assignment, line: line, location: overwrite.location)
        let model = RenameModel(candidates: [candidate], chosen: candidate,
                                newName: RenamePlan.freeName(splitting: overwrite.name, in: resolution),
                                isFixed: true) { candidate, newName in
            RenamePlan.splitting(at: candidate.location, to: newName, in: resolution, source: source)
        }
        present(model, from: source)
    }

    /// Shows `model` in a popover at the selection; its rename is applied to `source`'s text.
    private func present(_ model: RenameModel, from source: SourceText) {
        guard let textView else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        model.commit = { [weak self, weak popover] plan in
            popover?.close()
            self?.apply(plan, from: source)
        }
        model.cancel = { [weak popover] in popover?.close() }
        renameModel = model
        popover.host(RenameView(model: model))
        let anchor = textView.revealedPopoverAnchor(for: textView.selectedRange())
        if textView.window != nil { popover.show(relativeTo: anchor, of: textView, preferredEdge: .maxY) }
    }

    /// Replaces every place in `plan` through the text view, as one undo step;
    /// nothing if the text changed since `source` was analysed.
    @discardableResult
    func apply(_ plan: RenamePlan, from source: SourceText) -> Bool {
        guard source.text == document.text else {
            RenameLog.refused("the file changed since the rename was worked out")
            return false
        }
        let ranges = plan.ranges.compactMap { source.utf16Range(of: $0) }
        guard ranges.count == plan.ranges.count else { return false }
        let length = (plan.newName as NSString).length
        return replace(ranges, with: ranges.map { _ in plan.newName }, actionName: Self.renameActionName) { selection in
            Self.moved(selection, past: ranges, by: length)
        }
    }

    static let renameActionName = "Rename"

    /// The text view's own context menu, with Rename Symbol… first, for the name
    /// clicked, Inline on a variable's name, Extract… for a selection, and Surround With…. Added through AppKit's delegate hook for changing the menu
    /// it has built, which also hands over the character clicked.
    func textView(_ view: NSTextView, menu: NSMenu, for event: NSEvent, at charIndex: Int) -> NSMenu? {
        guard view.isEditable else { return menu }
        let rename = NSMenuItem(title: RefactorCommands.renameTitle, action: #selector(SourceNSTextView.renameSymbol(_:)),
                                keyEquivalent: "")
        rename.target = view
        rename.representedObject = charIndex
        menu.insertItem(rename, at: 0)
        var next = 1
        if isVariable(at: charIndex) {
            let inline = NSMenuItem(title: RefactorCommands.inlineTitle, action: #selector(SourceNSTextView.inlineVariable(_:)),
                                    keyEquivalent: "")
            inline.target = view
            inline.representedObject = charIndex
            menu.insertItem(inline, at: next)
            next += 1
        }
        // Extract… for a selection: what it would become is the popover's to say.
        if view.selectedRange().length > 0 {
            let extract = NSMenuItem(title: RefactorCommands.extractTitle,
                                     action: #selector(SourceNSTextView.extractSelection(_:)), keyEquivalent: "")
            extract.target = view
            menu.insertItem(extract, at: next)
            next += 1
        }
        // Surround With… for the selection, or with none from the place clicked.
        let surround = NSMenuItem(title: RefactorCommands.surroundTitle, action: #selector(SourceNSTextView.surroundWith(_:)),
                                  keyEquivalent: "")
        surround.target = view
        surround.representedObject = charIndex
        menu.insertItem(surround, at: next)
        next += 1
        menu.insertItem(.separator(), at: next)
        return menu
    }

    func popoverDidShow(_ notification: Notification) {
        renameModel?.hasShown = true
        extractModel?.hasShown = true
        surroundModel?.hasShown = true
    }

    /// Where `selection` is once each of `ranges` holds a name `length` long.
    static func moved(_ selection: NSRange, past ranges: [NSRange], by length: Int) -> NSRange {
        let before = ranges.filter { NSMaxRange($0) <= selection.location }
        let shift = before.reduce(0) { $0 + length - $1.length }
        if let inside = ranges.first(where: { NSLocationInRange(selection.location, $0) }) {
            return NSRange(location: inside.location + shift, length: length)
        }
        return NSRange(location: selection.location + shift, length: selection.length)
    }
}
