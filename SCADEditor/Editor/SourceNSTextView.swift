import AppKit

/// The editor's `NSTextView`: keeps `overlay` (the column guide's wash)
/// above everything else in it. TextKit 2 draws text in views of its own,
/// which it adds as the text is laid out, after the overlay; left alone they
/// would cover the wash, and text past the guide wouldn't be dimmed.
final class SourceNSTextView: NSTextView {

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
