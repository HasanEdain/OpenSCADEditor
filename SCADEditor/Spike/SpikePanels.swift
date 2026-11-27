#if DEBUG
import AppKit
import UniformTypeIdentifiers

/// The open panels the render spike asks the user to answer. Each URL a
/// panel returns is readable by the app for the rest of its run.
enum SpikePanels {

    /// Asks where OpenSCAD is installed, starting in /Applications.
    static func chooseOpenSCAD() -> URL? {
        let panel = NSOpenPanel()
        panel.message = "Choose your OpenSCAD app"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        return run(panel)
    }

    /// Asks for one .scad file: a grant for that file alone.
    static func chooseFile() -> URL? {
        let panel = NSOpenPanel()
        panel.message = "Choose a .scad file (only this file is granted)"
        panel.allowedContentTypes = [UTType(filenameExtension: "scad") ?? .data]
        return run(panel)
    }

    /// Asks for a folder: a grant for everything inside it.
    static func chooseFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.message = "Choose a folder of .scad files (the whole folder is granted)"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        return run(panel)
    }

    private static func run(_ panel: NSOpenPanel) -> URL? {
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}
#endif
