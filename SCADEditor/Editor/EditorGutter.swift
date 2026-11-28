import AppKit

/// The gutter beside the text: the scroll view's vertical ruler, the text
/// view its client (`Spikes/FoldGutter.md`). Always shown, so the text never
/// shifts when the first control appears, and as wide as a control a line
/// high plus padding, so it follows the font. It finds the lines in view
/// from the viewport's layout fragments and hands each to `drawRow`, which
/// what the gutter holds (folding, then line numbers) sets; on its own it
/// draws only its background.
final class EditorGutter: NSRulerView {

    /// Space either side of a control, in points.
    static let padding: CGFloat = 3

    /// Draws one line's controls in its band, in the gutter's coordinates.
    var drawRow: ((GutterRow) -> Void)?
    /// A click on a line's band.
    var clickRow: ((GutterRow) -> Void)?
    /// Whether the pointer is over the gutter, for controls shown only then.
    private(set) var isHovering = false

    /// The width for text in `font`: a control as high as a line, padded.
    static func thickness(for font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender + font.leading) + 2 * padding
    }

    /// The lines in view, top to bottom, in the gutter's coordinates.
    func rowsInView() -> [GutterRow] {
        guard let textView = clientView as? NSTextView, let layout = textView.textLayoutManager,
              let content = layout.textContentManager,
              let viewport = layout.textViewportLayoutController.viewportRange else { return [] }
        let origin = textView.textContainerOrigin
        var rows: [GutterRow] = []
        layout.enumerateTextLayoutFragments(from: viewport.location, options: [.ensuresLayout]) { fragment in
            guard fragment.rangeInElement.location.compare(viewport.endLocation) == .orderedAscending else { return false }
            let band = fragment.layoutFragmentFrame.offsetBy(dx: origin.x, dy: origin.y)
            let top = convert(NSPoint(x: 0, y: band.minY), from: textView).y
            let bottom = convert(NSPoint(x: 0, y: band.maxY), from: textView).y
            let first = fragment.textLineFragments.first?.typographicBounds.height ?? band.height
            let location = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
            rows.append(GutterRow(location: location,
                                  frame: NSRect(x: 0, y: min(top, bottom), width: ruleThickness, height: abs(bottom - top)),
                                  lineHeight: first))
            return true
        }
        return rows
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { setHovering(true) }

    override func mouseExited(with event: NSEvent) { setHovering(false) }

    func setHovering(_ hovering: Bool) {
        guard hovering != isHovering else { return }
        isHovering = hovering
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let row = rowsInView().first(where: { $0.frame.minY <= point.y && point.y < $0.frame.maxY }) else { return }
        clickRow?(row)
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let drawRow else { return }
        for row in rowsInView() where row.frame.intersects(rect) { drawRow(row) }
    }
}
