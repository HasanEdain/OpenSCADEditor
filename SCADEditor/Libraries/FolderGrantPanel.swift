import AppKit
import os

/// Asks for a folder to grant: the open panel, starting at the folder that
/// would cover the file wanted. A folder that doesn't hold the file is
/// refused with an alert, rather than granted to no purpose.
enum FolderGrantPanel {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    /// Asks, then grants the chosen folder through `access`.
    static func ask(for need: AccessNeed, through access: LibraryAccess) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = need.folder
        panel.prompt = "Grant Access"
        let by = need.neededBy.map { " for \($0.name)" } ?? ""
        panel.message = "SCADEditor needs to read \(need.name)\(by). Choose a folder that holds it, such as your project’s folder."
        panel.begin { response in
            guard response == .OK, let folder = panel.url else { return }
            guard LibraryResolver.contains(folder, need.file) else {
                refuse(folder, for: need)
                return
            }
            do {
                try access.grant(folder)
            } catch {
                logger.error("couldn't remember a granted folder: \(error.localizedDescription, privacy: .public)")
                NSAlert(error: error).runModal()
            }
        }
    }

    private static func refuse(_ folder: URL, for need: AccessNeed) {
        let alert = NSAlert()
        alert.messageText = "“\(folder.lastPathComponent)” doesn’t contain \(need.name)."
        alert.informativeText = "Choose a folder that holds the file, such as “\(need.folder.lastPathComponent)”."
        alert.runModal()
    }
}
