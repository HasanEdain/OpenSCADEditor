import AppKit
import UniformTypeIdentifiers
import os

/// The save panel Export STL shows the first time a model is exported, or
/// when its last export has gone: `box.stl` suggested beside `box.scad`.
/// The file chosen is writable until the app quits, and long enough to
/// make the bookmark that remembers it.
enum ExportPanel {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "export")

    /// The STL file type macOS declares, by its extension.
    static let stlType = UTType(filenameExtension: "stl")

    /// The file chosen for `model`'s STL, or `nil` if the panel was cancelled.
    static func chooseSTL(for model: URL, in window: NSWindow?) async -> URL? {
        let panel = NSSavePanel()
        panel.directoryURL = model.deletingLastPathComponent()
        if let stlType {
            panel.allowedContentTypes = [stlType]
            // The panel adds the extension to the allowed type's name.
            panel.nameFieldStringValue = model.deletingPathExtension().lastPathComponent
        } else {
            logger.error("macOS declares no type for .stl, so the panel names the file itself")
            panel.nameFieldStringValue = model.deletingPathExtension().appendingPathExtension("stl").lastPathComponent
        }
        panel.prompt = "Export"
        panel.message = "Choose where to export the STL. Later exports of this model replace it without asking."
        let response: NSApplication.ModalResponse
        if let window {
            response = await withCheckedContinuation { continuation in
                panel.beginSheetModal(for: window) { continuation.resume(returning: $0) }
            }
        } else {
            response = panel.runModal()
        }
        guard response == .OK else { return nil }
        return panel.url
    }
}
