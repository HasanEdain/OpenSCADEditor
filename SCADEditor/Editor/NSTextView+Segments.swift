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
}
