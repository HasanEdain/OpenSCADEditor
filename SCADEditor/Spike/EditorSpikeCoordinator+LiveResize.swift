#if DEBUG
import AppKit
import os

/// The `live-resize-drawing` experiment: a TextKit 2 text view leaves the
/// area a live resize uncovers empty until the resize ends, ours and a plain
/// one alike. Here, each frame change during a live resize lays the viewport
/// out and marks the view for display at once, timed, to see whether that
/// fills the area and what it costs.
extension EditorSpikeCoordinator {

    private static let resizeLogger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "spike")

    /// A wider window changes the text view's frame; a taller one only the
    /// clip view's, the text view's height being its text's. Both are watched.
    func observeLiveResize(of textView: NSTextView) {
        let views: [NSView] = [textView] + (textView.enclosingScrollView.map { [$0.contentView] } ?? [])
        for view in views {
            view.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(frameChanged(_:)),
                                                   name: NSView.frameDidChangeNotification, object: view)
        }
    }

    @objc func frameChanged(_ notification: Notification) {
        guard let textView, textView.inLiveResize, let layout = textView.textLayoutManager else { return }
        let start = ContinuousClock.now
        layout.textViewportLayoutController.layoutViewport()
        textView.needsDisplay = true
        let elapsed = (ContinuousClock.now - start).components
        let ms = Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15
        let json = #"{"event": "spike.liveResizeLayout", "v": 1, "widthPt": \#(Int(textView.frame.width)), "shownHeightPt": \#(Int(textView.visibleRect.height)), "ms": \#(ms)}"#
        Self.resizeLogger.notice("\(json, privacy: .public)")
    }
}
#endif
