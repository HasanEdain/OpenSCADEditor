import AppKit
import os

/// Asks for a folder to grant: the open panel, starting at the folder that
/// would cover the file wanted. A folder that doesn't hold the file is
/// refused with an alert, rather than granted to no purpose.
enum FolderGrantPanel {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    /// Asks for a `use` or `include`'s file, then grants the chosen folder through `access`.
    static func ask(for need: AccessNeed, through access: LibraryAccess) {
        ask(name: need.name, file: need.file, folder: need.folder,
            reason: need.neededBy.map { " for \($0.name)" } ?? "", through: access)
    }

    /// Asks for a file a render couldn't read, then grants the chosen folder through `access`.
    static func ask(for unread: UnreadFile, through access: LibraryAccess) {
        ask(name: unread.file.lastPathComponent, file: unread.file, folder: unread.folder,
            reason: " to render", through: access)
    }

    /// Asks for `file`, shown as `name`, starting at `folder`; `reason`
    /// follows the name in the panel's message.
    private static func ask(name: String, file: URL, folder: URL, reason: String, through access: LibraryAccess) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        panel.prompt = "Grant Access"
        panel.message = "SCADEditor needs to read \(name)\(reason). Choose a folder that holds it, such as your project’s folder."
        panel.begin { response in
            guard response == .OK, let chosen = panel.url else { return }
            guard LibraryResolver.contains(chosen, file) else {
                refuse(chosen, name: name, suggested: folder)
                return
            }
            do {
                try access.grant(chosen)
            } catch {
                logger.error("couldn't remember a granted folder: \(error.localizedDescription, privacy: .public)")
                NSAlert(error: error).runModal()
            }
        }
    }

    private static func refuse(_ folder: URL, name: String, suggested: URL) {
        let alert = NSAlert()
        alert.messageText = "“\(folder.lastPathComponent)” doesn’t contain \(name)."
        alert.informativeText = "Choose a folder that holds the file, such as “\(suggested.lastPathComponent)”."
        alert.runModal()
    }
}
