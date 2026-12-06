import AppKit
import SwiftUI

/// Line markers in the text view. Each marked line's badge goes after the
/// end of its last row when the whole message fits before the view's right
/// edge; otherwise under the line, its message wrapping, in rows made by
/// display-only paragraph spacing (never a character: `ENGINEERING_LOCAL.md`).
/// Badges are placed for the lines in view only, again after each layout of
/// the viewport (edits, scrolling, resizing), so they follow TextKit's real
/// line positions; they sit above the text and below the column guide's wash.
extension SourceTextCoordinator {

    /// Between the text (0) and the column guide's wash.
    private static let markerLevel: CGFloat = 0.5
    /// Space between a line's text and its marker.
    private static let gap: CGFloat = 12
    /// Space kept above and below a badge, so neighbours don't touch.
    private static let inset: CGFloat = 2
    /// The narrowest a marker is cut to: room for its icon.
    private static let minimumWidth: CGFloat = 28

    /// Where one line's badge goes: after its text, or under it.
    private struct Placement {
        let frame: NSRect
        let wraps: Bool
    }

    /// Shows `markers` in place of the messages shown before, beside the
    /// last render's markers that don't repeat them and the folds' badges.
    func setMarkers(_ markers: [LineMarker]) {
        let messages = markers.filter { $0.kind != .folded && $0.stage != .render }
        lineMarkers = LineMarkers(messages + renderMarkers.notRepeating(messages) + foldBadges())
        placeMarkers()
    }

    /// Places the badges of the marked lines in view, giving rows to those
    /// that wrap, and removes the rest. Only the lines in view are measured
    /// and laid out: a file can have thousands of marked lines. The viewport
    /// is laid out first if it isn't (just after a resize); badges are never
    /// removed for want of one.
    func placeMarkers() {
        guard !isPlacingMarkers, let textView, let layout = textView.textLayoutManager,
              let content = layout.textContentManager else { return }
        isPlacingMarkers = true
        defer { isPlacingMarkers = false }
        observeScrolling(of: textView)
        if layout.textViewportLayoutController.viewportRange == nil {
            layout.textViewportLayoutController.layoutViewport()
        }
        guard let shown = visibleOffsets(layout, content) else { return }
        let text = textView.string as NSString
        // A folded line has no row to place a badge on; with folds closed the
        // view's offsets reach across many hidden lines.
        let inView = lineMarkers.groups(in: text, lines: shown).filter { !foldState.hides(lineStartingAt: $0.lineStart) }
        let placements = inView.reduce(into: [Int: Placement]()) { placements, group in
            placements[group.lineStart] = placement(for: group, in: textView, layout, content)
        }
        // Rows for the lines in view; those out of view keep theirs, so lines
        // above don't move as they scroll away.
        var rows = markerRows.filter { !shown.contains($0.key) }
        for (lineStart, placement) in placements where placement.wraps {
            rows[lineStart] = placement.frame.height + 2 * Self.inset
        }
        if giveRows(to: rows, in: textView) {
            // New spacing invalidates the viewport; lay it out again first.
            layout.textViewportLayoutController.layoutViewport()
        }
        guard let visible = visibleOffsets(layout, content) else { return }
        var placed: Set<Int> = []
        for group in lineMarkers.groups(in: text, lines: visible) where !foldState.hides(lineStartingAt: group.lineStart) {
            guard let placement = placement(for: group, in: textView, layout, content) else { continue }
            let badge = markerViews[group.lineStart] ?? makeBadge(in: textView)
            badge.rootView = LineMarkerBadge(group: group, height: placement.frame.height, wraps: placement.wraps)
            badge.frame = placement.frame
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
        // Frames are set here; the badge imposes no size of its own.
        badge.sizingOptions = []
        badge.wantsLayer = true
        badge.layer?.zPosition = Self.markerLevel
        textView.addSubview(badge)
        return badge
    }

    /// The UTF-16 offsets the viewport shows; `nil` while it isn't laid out.
    func visibleOffsets(_ layout: NSTextLayoutManager, _ content: NSTextContentManager) -> Range<Int>? {
        guard let viewport = layout.textViewportLayoutController.viewportRange else { return nil }
        let start = content.offset(from: content.documentRange.location, to: viewport.location)
        let end = content.offset(from: content.documentRange.location, to: viewport.endLocation)
        return start ..< max(start, end) + 1
    }

    /// A line's last row, in the text view's coordinates, and where its
    /// text starts. The last line, ended by a return, also holds TextKit's
    /// empty extra row for the caret below it, which isn't one of its rows.
    private func lastRow(of lineStart: Int, in textView: NSTextView, _ layout: NSTextLayoutManager,
                         _ content: NSTextContentManager) -> (rect: NSRect, textStart: CGFloat)? {
        guard let location = content.location(content.documentRange.location, offsetBy: lineStart) else { return nil }
        // After a resize the line may not be laid out for the new width yet.
        layout.ensureLayout(for: NSTextRange(location: location))
        guard let fragment = layout.textLayoutFragment(for: location),
              let first = fragment.textLineFragments.first else { return nil }
        let row = fragment.textLineFragments.last { $0.characterRange.length > 0 } ?? first
        let origin = textView.textContainerOrigin
        let frame = fragment.layoutFragmentFrame
        let bounds = row.typographicBounds
        let rect = NSRect(x: origin.x + frame.minX + bounds.minX, y: origin.y + frame.minY + bounds.minY,
                          width: bounds.width, height: bounds.height)
        return (rect, origin.x + frame.minX + first.typographicBounds.minX)
    }

    /// The badge's ideal size, on one line or wrapped to `width`, rounded
    /// up: the measure rounds a fractional width down (105.5 to 105), and
    /// half a point short is enough to cut the message.
    /// Measured once per look, through one reused hosting controller.
    private func badgeSize(_ group: LineMarkerGroup, height: CGFloat, wrappedTo width: CGFloat? = nil) -> CGSize {
        let key = BadgeSizeKey(group, height: height, wrapWidth: width)
        if let known = badgeSizes[key] { return known }
        badgeSizer.rootView = LineMarkerBadge(group: group, height: height, wraps: width != nil)
        let size = badgeSizer.sizeThatFits(in: CGSize(width: width ?? .greatestFiniteMagnitude,
                                                      height: .greatestFiniteMagnitude))
        let rounded = CGSize(width: size.width.rounded(.up) + 1, height: size.height.rounded(.up))
        if badgeSizes.count >= Self.badgeSizeLimit { badgeSizes.removeAll(keepingCapacity: true) }
        badgeSizes[key] = rounded
        return rounded
    }

    /// How many measured sizes are kept before the cache starts again.
    private static let badgeSizeLimit = 2_000

    /// After the end of the line's last row when it fits before the view's
    /// right edge; otherwise under the line from where its text starts, its
    /// message wrapped to the room left.
    private func placement(for group: LineMarkerGroup, in textView: NSTextView, _ layout: NSTextLayoutManager,
                           _ content: NSTextContentManager) -> Placement? {
        guard let row = lastRow(of: group.lineStart, in: textView, layout, content) else { return nil }
        let height = row.rect.height - 2 * Self.inset
        let right = textView.bounds.maxX
        let afterText = row.rect.maxX + Self.gap
        let ideal = badgeSize(group, height: height).width
        if afterText + ideal <= right {
            return Placement(frame: NSRect(x: afterText, y: row.rect.minY + Self.inset, width: ideal, height: height),
                             wraps: false)
        }
        let width = max(Self.minimumWidth, right - row.textStart)
        let wrapped = badgeSize(group, height: height, wrappedTo: width)
        return Placement(frame: NSRect(x: row.textStart, y: row.rect.maxY + Self.inset,
                                       width: width, height: max(height, wrapped.height)), wraps: true)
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
        colorViewport()
    }
}
