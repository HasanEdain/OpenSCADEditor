import AppKit

extension NSTextView {

    /// Where `range` (UTF-16) is drawn, in the text view: one rectangle per
    /// row it covers, from the layout's own text segments. Empty when it
    /// isn't laid out, or is hidden by a fold.
    func segmentRects(for range: NSRange) -> [NSRect] {
        guard let layout = textLayoutManager, let content = layout.textContentManager,
              let start = content.location(content.documentRange.location, offsetBy: range.location),
              let end = content.location(start, offsetBy: range.length),
              let textRange = NSTextRange(location: start, end: end) else { return [] }
        let origin = textContainerOrigin
        var rects: [NSRect] = []
        layout.enumerateTextSegments(in: textRange, type: .standard, options: []) { _, frame, _, _ in
            rects.append(frame.offsetBy(dx: origin.x, dy: origin.y))
            return true
        }
        return rects
    }

    /// Where a popover about `range` points, in the text view's own
    /// coordinates: its first segment; for an empty range (the caret), a
    /// thin rect at its place on its line, taken from the character after
    /// it, or before it at the end. Never `firstRect(forCharacterRange:)`,
    /// which is on screen: a popover given it points at the whole view.
    func popoverAnchor(for range: NSRange) -> NSRect {
        if range.length > 0, let first = segmentRects(for: range).first { return first }
        let length = (string as NSString).length
        let location = min(range.location, length)
        if location < length, let after = segmentRects(for: NSRange(location: location, length: 1)).first {
            return NSRect(x: after.minX, y: after.minY, width: Self.caretAnchorWidth, height: after.height)
        }
        if location > 0, let before = segmentRects(for: NSRange(location: location - 1, length: 1)).first {
            return NSRect(x: before.maxX, y: before.minY, width: Self.caretAnchorWidth, height: before.height)
        }
        let origin = textContainerOrigin
        return NSRect(x: origin.x, y: origin.y, width: Self.caretAnchorWidth, height: font?.boundingRectForFont.height ?? 0)
    }

    /// How wide a caret's anchor is: a sliver, so the popover points at a place.
    private static let caretAnchorWidth: CGFloat = 1
}
