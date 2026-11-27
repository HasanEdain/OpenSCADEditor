import AppKit
import SwiftUI

/// Line markers in the text view. Each marked line's badge goes after the
/// end of its last row when the whole message fits before the view's right
/// edge; otherwise on a row of its own under the line, made by display-only
/// paragraph spacing (never a character: `ENGINEERING_LOCAL.md`). Badges are
/// placed for the lines in view, again after edits, scrolling and resizing;
/// they sit above the text and below the column guide's wash.
extension SourceTextCoordinator {

    /// Between the text (0) and the column guide's wash.
    private static let markerLevel: CGFloat = 0.5
    /// Space between a line's text and its marker.
    private static let gap: CGFloat = 12
    /// The narrowest a marker is cut to: room for its icon.
    private static let minimumWidth: CGFloat = 28

    /// Shows `markers` in place of those shown before.
    func setMarkers(_ markers: [LineMarker]) {
        lineMarkers = LineMarkers(markers)
        placeMarkers()
    }

    /// Gives a row to each marker that doesn't fit after its line's text,
    /// lays out the badges of the lines in view, and removes the rest.
    func placeMarkers() {
        guard !isPlacingMarkers, let textView, let layout = textView.textLayoutManager,
              let content = layout.textContentManager else { return }
        isPlacingMarkers = true
        defer { isPlacingMarkers = false }
        observeScrolling(of: textView)
        let groups = lineMarkers.groups(in: textView.string as NSString)
        let rows = Set(groups.filter { !fitsAfterText($0, in: textView, layout, content) }.map(\.lineStart))
        if giveRows(to: rows, in: textView) {
            // New spacing invalidates the viewport; lay it out again first.
            layout.textViewportLayoutController.layoutViewport()
        }
        let visible = visibleOffsets(layout, content)
        var placed: Set<Int> = []
        for group in groups where visible.contains(group.lineStart) {
            guard let frame = badgeFrame(for: group, below: rows.contains(group.lineStart), in: textView, layout, content)
            else { continue }
            let badge = markerViews[group.lineStart] ?? makeBadge(in: textView)
            badge.rootView = LineMarkerBadge(group: group, height: frame.height)
            badge.frame = frame
            markerViews[group.lineStart] = badge
            placed.insert(group.lineStart)
        }
        for (lineStart, badge) in markerViews where !placed.contains(lineStart) {
            badge.removeFromSuperview()
            markerViews[lineStart] = nil
        }
    }

    private func makeBadge(in textView: NSTextView) -> NSHostingView<LineMarkerBadge> {
        let badge = NSHostingView(rootView: LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: []), height: 0))
        badge.wantsLayer = true
        badge.layer?.zPosition = Self.markerLevel
        textView.addSubview(badge)
        return badge
    }

    /// The UTF-16 offsets the viewport shows.
    private func visibleOffsets(_ layout: NSTextLayoutManager, _ content: NSTextContentManager) -> Range<Int> {
        guard let viewport = layout.textViewportLayoutController.viewportRange else { return 0 ..< 0 }
        let start = content.offset(from: content.documentRange.location, to: viewport.location)
        let end = content.offset(from: content.documentRange.location, to: viewport.endLocation)
        return start ..< max(start, end) + 1
    }

    /// A line's last row, in the text view's coordinates, and where its
    /// text starts and ends.
    private func lastRow(of lineStart: Int, in textView: NSTextView, _ layout: NSTextLayoutManager,
                         _ content: NSTextContentManager) -> (rect: NSRect, textStart: CGFloat)? {
        guard let location = content.location(content.documentRange.location, offsetBy: lineStart),
              let fragment = layout.textLayoutFragment(for: location),
              let first = fragment.textLineFragments.first, let row = fragment.textLineFragments.last else { return nil }
        let origin = textView.textContainerOrigin
        let frame = fragment.layoutFragmentFrame
        let bounds = row.typographicBounds
        let rect = NSRect(x: origin.x + frame.minX + bounds.minX, y: origin.y + frame.minY + bounds.minY,
                          width: bounds.width, height: bounds.height)
        return (rect, origin.x + frame.minX + first.typographicBounds.minX)
    }

    private func fittingWidth(_ group: LineMarkerGroup, height: CGFloat) -> CGFloat {
        NSHostingView(rootView: LineMarkerBadge(group: group, height: height)).fittingSize.width
    }

    /// Whether the whole badge fits between the end of the line's text and
    /// the view's right edge.
    private func fitsAfterText(_ group: LineMarkerGroup, in textView: NSTextView, _ layout: NSTextLayoutManager,
                               _ content: NSTextContentManager) -> Bool {
        guard let row = lastRow(of: group.lineStart, in: textView, layout, content) else { return true }
        return row.rect.maxX + Self.gap + fittingWidth(group, height: row.rect.height) <= textView.bounds.maxX
    }

    /// After the end of the line's last row, or on the row under it from
    /// where its text starts; cut short at the view's right edge.
    private func badgeFrame(for group: LineMarkerGroup, below: Bool, in textView: NSTextView,
                            _ layout: NSTextLayoutManager, _ content: NSTextContentManager) -> NSRect? {
        guard let row = lastRow(of: group.lineStart, in: textView, layout, content) else { return nil }
        let right = textView.bounds.maxX
        let x = below ? row.textStart : min(row.rect.maxX + Self.gap, right - Self.minimumWidth)
        let y = below ? row.rect.maxY : row.rect.minY
        let width = max(Self.minimumWidth, min(fittingWidth(group, height: row.rect.height), right - x))
        return NSRect(x: x, y: y, width: width, height: row.rect.height)
    }

    private func observeScrolling(of textView: NSTextView) {
        guard !isObservingScrolling, let clip = textView.enclosingScrollView?.contentView else { return }
        isObservingScrolling = true
        clip.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(viewportMoved(_:)),
                                               name: NSView.boundsDidChangeNotification, object: clip)
    }

    @objc func viewportMoved(_ notification: Notification) {
        placeMarkers()
    }
}
