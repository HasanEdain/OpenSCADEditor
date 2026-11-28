import AppKit

/// The gutter beside the text: the scroll view's vertical ruler, the text
/// view its client (`Spikes/FoldGutter.md`). Always shown, so the text never
/// shifts when the first control appears. Two columns: the line numbers'
/// (`numbersWidth`, set by whoever draws them; 0 when they're hidden), then
/// the controls', as wide as a control a line high plus padding, so it
/// follows the font. It finds the lines in view from the viewport's layout
/// fragments and hands each to `drawRow`, which what the gutter holds
/// (folding, line numbers) sets; on its own it draws only its background.
/// A click in the controls' column goes to `clickRow`; one in the numbers'
/// column selects lines through `selectRows`, a drag selecting every line it
/// crosses.
final class EditorGutter: NSRulerView {

    /// Space either side of a control, in points.
    static let padding: CGFloat = 3

    /// Draws one line's controls in its band, in the gutter's coordinates.
    var drawRow: ((GutterRow) -> Void)?
    /// A click on a line's band, in the controls' column.
    var clickRow: ((GutterRow) -> Void)?
    /// A click or drag in the numbers' column: select the lines from the
    /// row pressed to the row now under the pointer, joined to `base`, the
    /// selection when the press began, when shift was held.
    var selectRows: ((_ from: GutterRow, _ to: GutterRow, _ base: NSRange?) -> Void)?
    /// The row a drag in the numbers' column started on, and the selection it extends.
    private var drag: (anchor: GutterRow, base: NSRange?)?
    /// Whether the pointer is over the gutter, for controls shown only then.
    private(set) var isHovering = false

    /// The width of the line numbers' column, left of the controls.
    var numbersWidth: CGFloat = 0

    /// The controls' column for text in `font`: a control as high as a line, padded.
    static func controlWidth(for font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender + font.leading) + 2 * padding
    }

    /// Sizes the gutter for text in `font`, beside numbers `numbersWidth` wide;
    /// sets the thickness only when it changes, as setting it lays out the scroll view.
    func size(for font: NSFont, numbersWidth: CGFloat) {
        let thickness = numbersWidth + Self.controlWidth(for: font)
        guard thickness != ruleThickness || numbersWidth != self.numbersWidth else { return }
        self.numbersWidth = numbersWidth
        ruleThickness = thickness
        needsDisplay = true
    }

    /// Where the controls go, in a row's band: right of the numbers.
    func controlColumn(in row: GutterRow) -> NSRect {
        NSRect(x: numbersWidth, y: row.frame.minY, width: max(0, row.frame.width - numbersWidth), height: row.frame.height)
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
            let firstLine = fragment.textLineFragments.first
            let first = firstLine?.typographicBounds.height ?? band.height
            // The first row's baseline: its glyph origin, within its line fragment.
            let baseline = (firstLine.map { $0.typographicBounds.minY + $0.glyphOrigin.y } ?? first)
            let location = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
            let frame = NSRect(x: 0, y: min(top, bottom), width: ruleThickness, height: abs(bottom - top))
            // After a final newline, TextKit lays the empty last line out as
            // this fragment's last line: a row of its own, at the text's end.
            if let extra = fragment.textLineFragments.last, fragment.textLineFragments.count > 1,
               extra.characterRange.length == 0,
               fragment.rangeInElement.endLocation.compare(content.documentRange.endLocation) == .orderedSame {
                let extraTop = frame.minY + extra.typographicBounds.minY
                rows.append(GutterRow(location: location,
                                      frame: NSRect(x: 0, y: frame.minY, width: frame.width, height: extraTop - frame.minY),
                                      lineHeight: first, baseline: frame.minY + baseline))
                rows.append(GutterRow(location: content.offset(from: content.documentRange.location,
                                                               to: content.documentRange.endLocation),
                                      frame: NSRect(x: 0, y: extraTop, width: frame.width, height: frame.maxY - extraTop),
                                      lineHeight: extra.typographicBounds.height,
                                      baseline: extraTop + extra.glyphOrigin.y))
                return true
            }
            rows.append(GutterRow(location: location, frame: frame, lineHeight: first, baseline: frame.minY + baseline))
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
        guard let row = row(atY: point.y) else { return }
        guard point.x < numbersWidth else {
            if row.frame.minY <= point.y && point.y < row.frame.maxY { clickRow?(row) }
            return
        }
        let base = event.modifierFlags.contains(.shift) ? (clientView as? NSTextView)?.selectedRange() : nil
        drag = (row, base)
        selectRows?(row, row, base)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let drag else { return }
        // Past the top or bottom, the text scrolls, and the drag reaches the row at the edge.
        _ = (clientView as? NSTextView)?.autoscroll(with: event)
        let point = convert(event.locationInWindow, from: nil)
        guard let row = row(atY: point.y) else { return }
        selectRows?(drag.anchor, row, drag.base)
    }

    override func mouseUp(with event: NSEvent) {
        drag = nil
    }

    /// The row in view at `y`; above the first, the first; below the last, the last.
    private func row(atY y: CGFloat) -> GutterRow? {
        let rows = rowsInView()
        return rows.first { y < $0.frame.maxY } ?? rows.last
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let drawRow else { return }
        for row in rowsInView() where row.frame.intersects(rect) { drawRow(row) }
    }
}
