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
