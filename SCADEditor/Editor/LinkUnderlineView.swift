import AppKit

/// The underline under the name a ⌘-click would jump from, drawn beneath
/// the text as the placeholder tokens are, so the letters are untouched.
final class LinkUnderlineView: NSView {

    /// The name's rows, in the text view's coordinates; empty for none.
    var rows: [NSRect] = [] {
        didSet { if rows != oldValue { needsDisplay = true } }
    }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.linkColor.setFill()
        for row in rows where row.intersects(dirtyRect) {
            NSRect(x: row.minX, y: row.maxY - Self.thickness, width: row.width, height: Self.thickness).fill()
        }
    }

    private static let thickness: CGFloat = 1
}
