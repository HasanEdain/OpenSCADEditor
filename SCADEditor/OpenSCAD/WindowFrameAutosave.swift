import AppKit
import SwiftUI
import os

/// Gives the window it's placed in AppKit's frame autosave under `name`:
/// the window takes its last size and place when it opens, and keeps them
/// across launches. SwiftUI keeps a window's frame only through state
/// restoration, which macOS skips while "Close windows when quitting an
/// application" is on (its default), and which the Render window doesn't
/// use; the autosave is kept in the app's preferences either way.
struct WindowFrameAutosave: NSViewRepresentable {

    let name: String

    func makeNSView(context: Context) -> Probe {
        Probe(name: name)
    }

    func updateNSView(_ view: Probe, context: Context) {}

    /// An empty view that, once in a window, gives that window the autosave.
    final class Probe: NSView {

        private let name: String
        private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "windows")

        init(name: String) {
            self.name = name
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, window.frameAutosaveName != name else { return }
            // Takes the saved frame, if there is one, before saving starts.
            window.setFrameUsingName(name)
            if !window.setFrameAutosaveName(name) {
                Self.logger.error("another window already saves its frame as \(self.name, privacy: .public); this one won't be kept")
            }
        }
    }
}

#Preview {
    Text("This window keeps its size and place")
        .padding()
        .background(WindowFrameAutosave(name: "preview.windowFrame"))
}
