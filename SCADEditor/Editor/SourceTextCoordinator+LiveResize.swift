import AppKit

/// A taller window shows more of the text: the text view's height is its
/// text's, so only the clip view's frame changes, and TextKit 2 left the
/// uncovered rows empty until a live resize ended. The viewport is laid out
/// and drawn as the clip view grows instead (`live-resize-drawing`, found
/// in the editor spike); its layout then places markers and colors as any does.
extension SourceTextCoordinator {

    func observeClipResizing(of textView: NSTextView) {
        guard let clip = textView.enclosingScrollView?.contentView else { return }
        clip.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipResized(_:)),
                                               name: NSView.frameDidChangeNotification, object: clip)
    }

    @objc func clipResized(_ notification: Notification) {
        guard let textView, let layout = textView.textLayoutManager else { return }
        layout.textViewportLayoutController.layoutViewport()
        textView.needsDisplay = true
    }
}
