import AppKit
import SwiftUI
import os

/// Gives the editor window it's placed in its frame as it opens
/// (`EditorWindowPlacement`), and keeps the frame as the window moves and
/// resizes (`EditorFrames`), under the file's path once it has one. Nothing
/// is kept while the window is in full screen. Placement is AppKit's, as
/// SwiftUI keeps a document window's frame only through state restoration,
/// which macOS skips while "Close windows when quitting an application" is
/// on, its default.
struct EditorWindowFrames: NSViewRepresentable {

    let fileURL: URL?

    func makeNSView(context: Context) -> Probe {
        Probe(fileURL: fileURL)
    }

    func updateNSView(_ probe: Probe, context: Context) {
        probe.fileURL = fileURL
    }

    /// An empty view that, once in a window, places it and follows its frame.
    final class Probe: NSView {

        /// The file shown; saved as, its frame is kept under the new name at once.
        var fileURL: URL? {
            didSet { if oldValue != fileURL { rememberFrame() } }
        }

        /// Every editor window open, to find the foremost of the others.
        private static let editorWindows = NSHashTable<NSWindow>.weakObjects()
        private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "windows")
        private let defaults: UserDefaults
        private var observers: [any NSObjectProtocol] = []

        init(fileURL: URL?, defaults: UserDefaults = .standard) {
            self.fileURL = fileURL
            self.defaults = defaults
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            nil
        }

        private var path: String? {
            fileURL?.standardizedFileURL.path
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stopObserving()
            guard let window else { return }
            Self.editorWindows.add(window)
            place(window)
            observe(window)
        }

        private func place(_ window: NSWindow) {
            let frames = EditorFrames.load(from: defaults)
            let foremost = NSApp.orderedWindows.first { $0 !== window && $0.isVisible && Self.editorWindows.contains($0) }
            guard let placement = EditorWindowPlacement.place(saved: path.flatMap(frames.frame(forPath:)),
                                                              foremost: foremost?.frame, last: frames.last,
                                                              screens: NSScreen.screens.map(\.visibleFrame)) else {
                Self.logger.notice("an editor window opens where SwiftUI puts it: no frame saved and no editor window open")
                return
            }
            // Ours, not the window controller's own cascade.
            window.windowController?.shouldCascadeWindows = false
            window.setFrame(placement.frame, display: true)
            Self.logger.notice("an editor window opens by its \(placement.rule.rawValue, privacy: .public) frame")
        }

        private func observe(_ window: NSWindow) {
            let center = NotificationCenter.default
            let names = [NSWindow.didMoveNotification, NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification]
            observers = names.map { name in
                center.addObserver(forName: name, object: window, queue: nil) { [weak self] _ in
                    MainActor.assumeIsolated { self?.rememberFrame() }
                }
            }
        }

        private func stopObserving() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
        }

        /// Keeps the window's frame, once a drag-resize ends rather than at every step of it.
        private func rememberFrame() {
            guard let window, !window.styleMask.contains(.fullScreen), !window.inLiveResize else { return }
            var frames = EditorFrames.load(from: defaults)
            frames.remember(window.frame, forPath: path)
            frames.save(to: defaults)
        }
    }
}

#Preview {
    Text("This window opens where it was")
        .padding()
        .background(EditorWindowFrames(fileURL: nil))
}
