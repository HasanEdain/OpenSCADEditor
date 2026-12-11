import AppKit
import UniformTypeIdentifiers

/// The panels Export Variants… opens: a set file to read, and the folder
/// to write into. A panel's choice is readable, and the folder writable,
/// until the app quits.
enum BatchExportPanels {

    /// Asks for a parameter-set file, starting in `folder`.
    static func openSetFile(startingAt folder: URL?, then use: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        panel.directoryURL = folder
        panel.prompt = "Open"
        panel.message = "Choose the parameter-set file whose sets to export, as OpenSCAD’s customizer saves it."
        panel.begin { response in
            guard response == .OK, let chosen = panel.url else { return }
            use(chosen)
        }
    }

    /// Asks for the folder to write a batch into, starting in `folder`.
    static func chooseFolder(startingAt folder: URL?, then use: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        panel.prompt = "Choose"
        panel.message = "Choose the folder to save each set’s files in."
        panel.begin { response in
            guard response == .OK, let chosen = panel.url else { return }
            use(chosen)
        }
    }
}
