import AppKit
import os

/// Saves the document shown in a window, as File › Save would, and says
/// where it was saved. SwiftUI offers no save a view can wait on, but on
/// macOS each `DocumentGroup` window is backed by an `NSDocument`, which
/// `NSDocumentController` finds from its window (checked in the debugger,
/// 2026-12-12). `save(withDelegate:didSave:contextInfo:)` saves at once
/// when the document has a file, shows the save panel when it has none,
/// and reports whether it saved either way.
enum DocumentSaver {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "export")

    /// The saved file, or `nil` if the save was cancelled or failed (AppKit
    /// shows a failure itself), or no document could be found for `window`.
    static func save(_ window: NSWindow?) async -> URL? {
        guard let window, let document = NSDocumentController.shared.document(for: window) else {
            logger.error("no document was found for the window, so it wasn't saved")
            return nil
        }
        let saved = await withCheckedContinuation { continuation in
            let callback = SaveCallback { continuation.resume(returning: $0) }
            document.save(withDelegate: callback, didSave: SaveCallback.selector, contextInfo: callback.retainedContext)
        }
        guard saved, let url = document.fileURL else {
            logger.notice("the document wasn't saved, so nothing was exported")
            return nil
        }
        return url
    }
}
