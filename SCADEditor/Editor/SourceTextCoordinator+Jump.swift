import AppKit
import SwiftUI

/// Jump to definition (`DefinitionLookup`): ⌘-click a name, or ⌃⌘J at the
/// caret, selects the definition scope resolution says it means, opening a
/// fold that hides it; a name defined elsewhere, built in, or nowhere gets a
/// note at the name instead (`DefinitionNoteView`). Go Back (⌃⌘←) returns
/// to where each jump left from (`JumpHistory`). While ⌘ is held, the name
/// under the pointer is underlined (`LinkUnderlineView`).
extension SourceTextCoordinator {

    func attachJumps() {
        guard let sourceView = textView as? SourceNSTextView else { return }
        sourceView.jumpToDefinitionAt = { [weak self] location in self?.jumpToDefinition(at: location) ?? false }
        sourceView.goBackCommand = { [weak self] in self?.goBack() }
        sourceView.linkHover = { [weak self] location in self?.underlineLink(at: location) }
        sourceView.renameCommand = { [weak self] location in self?.showRename(at: location) }
        sourceView.extractCommand = { [weak self] in self?.showExtract() }
        sourceView.inlineCommand = { [weak self] location in self?.inline(at: location) }
    }

    /// Where a use of a name at `location` (UTF-16) leads, while the text up to it is the text analysed.
    func definitionTarget(at location: Int) -> (target: DefinitionTarget, use: NameUse)? {
        guard let analysis, let offset = analysis.source.offset(utf16: location),
              analysis.isCurrent(upTo: offset, in: SourceText(document.text)),
              let use = DefinitionLookup.use(at: offset, in: analysis.resolution),
              let target = DefinitionLookup.target(at: offset, in: analysis.resolution) else { return nil }
        return (target, use)
    }

    /// Jumps from the name at `location`, or notes where it comes from; `false` when no name is there.
    @discardableResult
    func jumpToDefinition(at location: Int) -> Bool {
        guard let textView, let analysis, let (target, use) = definitionTarget(at: location) else { return false }
        if case .here(let name) = target, let range = analysis.source.utf16Range(of: name) {
            jumpHistory.push(textView.selectedRange())
            textView.window?.makeFirstResponder(textView)
            textView.setSelectedRange(range)
            textView.scrollRangeToVisible(range)
        } else if let note = target.note, let at = analysis.source.utf16Range(of: use.range) {
            showDefinitionNote(note, at: at)
        }
        return true
    }

    /// ⌃⌘←: back to where the last jump left from.
    func goBack() {
        guard let textView, let place = jumpHistory.pop() else { return }
        let length = (textView.string as NSString).length
        let clamped = NSRange(location: min(place.location, length), length: min(place.length, length - min(place.location, length)))
        textView.setSelectedRange(clamped)
        textView.scrollRangeToVisible(clamped)
    }

    func showDefinitionNote(_ note: String, at range: NSRange) {
        guard let textView else { return }
        definitionNote = note
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: DefinitionNoteView(note: note))
        let anchor = textView.segmentRects(for: range).first ?? textView.firstRect(forCharacterRange: range, actualRange: nil)
        if textView.window != nil { popover.show(relativeTo: anchor, of: textView, preferredEdge: .maxY) }
        definitionPopover?.close()
        definitionPopover = popover
    }

    /// The caret moved or the text changed: the note goes.
    func closeDefinitionNote() {
        definitionPopover?.close()
        definitionPopover = nil
        definitionNote = nil
    }

    /// Underlines the name at `location` (UTF-16), or nothing for `nil`.
    func underlineLink(at location: Int?) {
        guard let textView else { return }
        var rows: [NSRect] = []
        if let location, let analysis, let (_, use) = definitionTarget(at: location),
           let range = analysis.source.utf16Range(of: use.range) {
            rows = textView.segmentRects(for: range)
        }
        if linkUnderline.superview == nil, !rows.isEmpty { textView.addSubview(linkUnderline, positioned: .below, relativeTo: nil) }
        linkUnderline.frame = textView.bounds
        linkUnderline.rows = rows
        (rows.isEmpty ? NSCursor.iBeam : NSCursor.pointingHand).set()
    }
}
