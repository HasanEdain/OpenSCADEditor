import AppKit

/// The editor's `NSTextView`: keeps `overlay` (the column guide's line)
/// above everything else in it. TextKit 2 draws text in views of its own,
/// which it adds as the text is laid out, after the overlay; left alone they
/// would cover the line. And
/// says when TextKit has laid out the viewport, the moment what is in view
/// is known (`viewportLaidOut`).
final class SourceNSTextView: NSTextView {

    /// Called after each layout of the viewport: the first, scrolling,
    /// resizing and edits.
    var viewportLaidOut: (() -> Void)?
    /// Folds as the View menu's commands ask (`FoldCommand`).
    var foldCommand: ((FoldCommand) -> Void)?
    /// Opens the folds holding a range about to be shown (`EditorFindClient`).
    var revealFolds: ((NSRange) -> Void)?
    /// Opens the completion list: ⌥Esc and F5 send `complete:`.
    var requestCompletion: (() -> Void)?
    /// Lists the file's definitions at the caret (`NavigateCommands`).
    var showDefinitionsMenu: (() -> Void)?
    /// Jumps from the name at a location (UTF-16); `false` when no name is there.
    var jumpToDefinitionAt: ((Int) -> Bool)?
    /// Back to where the last jump left from.
    var goBackCommand: (() -> Void)?
    /// The pointer is over a location with ⌘ held, or `nil` once it isn't.
    var linkHover: ((Int?) -> Void)?
    /// Opens the rename popover (`RefactorCommands`), for the name at a
    /// location (UTF-16), or at the caret for `nil`.
    var renameCommand: ((Int?) -> Void)?
    /// Opens the extract popover for the selection (`RefactorCommands`).
    var extractCommand: (() -> Void)?
    /// Inlines the variable at a location (UTF-16), or at the caret for `nil` (`RefactorCommands`).
    var inlineCommand: ((Int?) -> Void)?
    /// Opens the Surround With… popover for the selection, or with none from
    /// a location (UTF-16), or the caret for `nil` (`RefactorCommands`).
    var surroundCommand: ((Int?) -> Void)?
    /// The find bar, our own rather than the text view's, which searches
    /// through a private client that skips folded lines
    /// (`Spikes/FindInFolds.md`); it and its client live as long as the view.
    let finder = NSTextFinder()
    private(set) lazy var findClient = EditorFindClient(textView: self)

    /// Sets up the find bar in `container`, the scroll view around the text.
    func attachFinder(to container: NSScrollView) {
        finder.client = findClient
        finder.findBarContainer = container
        finder.isIncrementalSearchingEnabled = true
    }

    /// Every change through the text view (typing, undo, a replacement)
    /// asks here first: the finder hears before the text changes, as its
    /// background search needs.
    override func shouldChangeText(inRanges affectedRanges: [NSValue], replacementStrings: [String]?) -> Bool {
        finder.noteClientStringWillChange()
        return super.shouldChangeText(inRanges: affectedRanges, replacementStrings: replacementStrings)
    }

    override func performTextFinderAction(_ sender: Any?) {
        guard let tag = (sender as? NSValidatedUserInterfaceItem)?.tag,
              let action = NSTextFinder.Action(rawValue: tag) else { return }
        finder.performAction(action)
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(performTextFinderAction(_:)), let action = NSTextFinder.Action(rawValue: item.tag) {
            return finder.validateAction(action)
        }
        return super.validateUserInterfaceItem(item)
    }

    /// Our completion list, never AppKit's word list.
    override func complete(_ sender: Any?) {
        requestCompletion?()
    }

    @objc func showDefinitions(_ sender: Any?) {
        showDefinitionsMenu?()
    }

    @objc func jumpToDefinition(_ sender: Any?) {
        _ = jumpToDefinitionAt?(selectedRange().location)
    }

    @objc func goBack(_ sender: Any?) {
        goBackCommand?()
    }

    @objc func renameSymbol(_ sender: Any?) {
        // From the context menu, the name clicked; from the Refactor menu, the caret's.
        renameCommand?((sender as? NSMenuItem)?.representedObject as? Int)
    }

    @objc func extractSelection(_ sender: Any?) {
        extractCommand?()
    }

    @objc func inlineVariable(_ sender: Any?) {
        // From the context menu, the name clicked; from the Refactor menu, the caret's.
        inlineCommand?((sender as? NSMenuItem)?.representedObject as? Int)
    }

    @objc func surroundWith(_ sender: Any?) {
        // From the context menu, the place clicked; from the Refactor menu, the caret.
        surroundCommand?((sender as? NSMenuItem)?.representedObject as? Int)
    }

    /// ⌘-click on a name jumps from it; elsewhere it is the text view's own.
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           jumpToDefinitionAt?(characterIndexForInsertion(at: convert(event.locationInWindow, from: nil))) == true {
            return
        }
        super.mouseDown(with: event)
    }

    /// Pointer moves, for the ⌘ underline, wherever the text view is shown.
    private lazy var hoverArea = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                                owner: self)

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if !trackingAreas.contains(hoverArea) { addTrackingArea(hoverArea) }
    }

    override func flagsChanged(with event: NSEvent) {
        super.flagsChanged(with: event)
        hoverLink(event)
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        hoverLink(event)
    }

    private func hoverLink(_ event: NSEvent) {
        guard let window else { return }
        let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let held = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
        linkHover?(held && bounds.contains(point) ? characterIndexForInsertion(at: point) : nil)
    }

    @objc func performFoldCommand(_ sender: Any?) {
        guard let tag = (sender as? NSMenuItem)?.tag, let command = FoldCommand(rawValue: tag) else { return }
        foldCommand?(command)
    }

    override func textViewportLayoutControllerDidLayout(_ controller: NSTextViewportLayoutController) {
        super.textViewportLayoutControllerDidLayout(controller)
        viewportLaidOut?()
    }

    var overlay: NSView? {
        didSet {
            oldValue?.removeFromSuperview()
            if let overlay { addSubview(overlay) }
        }
    }

    override func didAddSubview(_ subview: NSView) {
        super.didAddSubview(subview)
        guard let overlay, subview !== overlay else { return }
        addSubview(overlay, positioned: .above, relativeTo: nil)
    }
}
