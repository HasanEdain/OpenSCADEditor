import AppKit

/// Laid over the text from the column guide rightward: a line at the guide,
/// and a translucent wash past it (`ColumnGuide.washColor`), so code (and
/// markers) past the guide stand out. Clicks pass through to the text.
final class ColumnGuideView: NSView {

    override func draw(_ dirtyRect: NSRect) {
        ColumnGuide.washColor.withAlphaComponent(ColumnGuide.washStrength).setFill()
        dirtyRect.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: bounds.minX, y: dirtyRect.minY, width: 1, height: dirtyRect.height).fill()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
