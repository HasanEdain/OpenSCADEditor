import AppKit

/// Laid over the text from the column guide rightward: a line at the guide,
/// and a translucent wash of the background past it, so code (and markers)
/// past the guide read slightly dimmed. Clicks pass through to the text.
final class ColumnGuideView: NSView {

    var backgroundColor: NSColor = .textBackgroundColor {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        backgroundColor.withAlphaComponent(ColumnGuide.dimming).setFill()
        dirtyRect.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: bounds.minX, y: dirtyRect.minY, width: 1, height: dirtyRect.height).fill()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
