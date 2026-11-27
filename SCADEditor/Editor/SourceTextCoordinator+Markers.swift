import AppKit
import SwiftUI

/// Line markers in the text view: each line's badge placed after the end of
/// its last row, cut short at the view's right edge, for the lines in view
/// only, again after edits, scrolling and resizing. Above the text, below
/// the column guide's wash, so past the guide they are tinted with the code.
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

    /// Lays out the badges of the lines in view and removes the rest.
    func placeMarkers() {
        guard let textView, let layout = textView.textLayoutManager, let content = layout.textContentManager
        else { return }
        observeScrolling(of: textView)
        let visible = visibleOffsets(layout, content)
        var placed: Set<Int> = []
        for group in lineMarkers.groups(in: textView.string as NSString) where visible.contains(group.lineStart) {
            guard let frame = badgeFrame(for: group, in: textView, layout, content) else { continue }
            let badge = markerViews[group.lineStart] ?? makeBadge(in: textView)
            badge.rootView = LineMarkerBadge(group: group)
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
        let badge = NSHostingView(rootView: LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [])))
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

    /// After the end of the line's last row, its fitting width cut short at
    /// the view's right edge (never narrower than its icon).
    private func badgeFrame(for group: LineMarkerGroup, in textView: NSTextView, _ layout: NSTextLayoutManager,
                            _ content: NSTextContentManager) -> NSRect? {
        guard let location = content.location(content.documentRange.location, offsetBy: group.lineStart),
              let fragment = layout.textLayoutFragment(for: location),
              let row = fragment.textLineFragments.last else { return nil }
        let origin = textView.textContainerOrigin
        let rowBounds = row.typographicBounds
        let textEnd = origin.x + fragment.layoutFragmentFrame.minX + rowBounds.maxX
        let y = origin.y + fragment.layoutFragmentFrame.minY + rowBounds.minY
        let fitting = NSHostingView(rootView: LineMarkerBadge(group: group)).fittingSize.width
        let right = textView.bounds.maxX
        let x = min(textEnd + Self.gap, right - Self.minimumWidth)
        return NSRect(x: x, y: y, width: max(Self.minimumWidth, min(fitting, right - x)), height: rowBounds.height)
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
