import AppKit

/// Laid over the text from the column guide rightward: a line at the guide.
/// What lies past it is shown by its letters' dimming (coloring), never by a
/// wash over the background. Clicks pass through to the text.
///
/// Drawn by its layer's own properties, never by `draw(_:)`: drawn content
/// of a subview can land in the text view's backing store, behind the text
/// and across its whole width, which is what happened on screen. A layer
/// above its siblings (`zPosition`) is composited over the text instead.
final class ColumnGuideView: NSView {

    /// Above TextKit's text layers, which sit at the default 0.
    private static let aboveText: CGFloat = 1
    private static let lineWidth: CGFloat = 1

    private let line = CALayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.zPosition = Self.aboveText
        layer?.addSublayer(line)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        line.backgroundColor = NSColor.separatorColor.cgColor
    }

    override func layout() {
        super.layout()
        line.frame = CGRect(x: 0, y: 0, width: Self.lineWidth, height: bounds.height)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        line.frame = CGRect(x: 0, y: 0, width: Self.lineWidth, height: newSize.height)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
