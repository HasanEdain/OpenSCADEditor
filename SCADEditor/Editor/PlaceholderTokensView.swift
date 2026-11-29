import AppKit

/// The placeholders' rounded tokens, drawn beneath the text: the text
/// view's lowest subview, above its background and below the views TextKit
/// draws the text in, so the letters stay as they are. Takes no clicks.
final class PlaceholderTokensView: NSView {

    /// The tokens, in the text view's coordinates.
    var tokens: [NSRect] = [] {
        didSet { if tokens != oldValue { needsDisplay = true } }
    }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        Self.fill.setFill()
        for token in tokens where token.intersects(dirtyRect) {
            NSBezierPath(roundedRect: token.insetBy(dx: -Self.outset, dy: 0), xRadius: Self.radius, yRadius: Self.radius).fill()
        }
    }

    private static let fill = NSColor.selectedTextBackgroundColor.withAlphaComponent(tokenOpacity)
    private static let tokenOpacity: CGFloat = 0.5
    private static let radius: CGFloat = 4
    /// How far a token reaches past its letters on either side.
    private static let outset: CGFloat = 2
}
