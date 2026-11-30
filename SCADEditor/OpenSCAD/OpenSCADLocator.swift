import AppKit
import UniformTypeIdentifiers
import os

/// The OpenSCAD the user chose, for every window: remembered across
/// launches as a read-only security-scoped bookmark (`OpenSCADBookmarkStore`),
/// its scope kept open while the app runs, checked when Render asks, and
/// chosen again through an open panel. Its own libraries join the library
/// search (`LibraryAccess`).
@Observable
final class OpenSCADLocator {

    /// Where the open panel starts, and the app it selects when it's there.
    static let applications = URL(filePath: "/Applications", directoryHint: .isDirectory)
    static let usualApp = applications.appending(path: "OpenSCAD.app", directoryHint: .isDirectory)

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "openscad")

    private(set) var install: OpenSCADInstall?
    private(set) var status: OpenSCADStatus = .notChosen
    private let store: OpenSCADBookmarkStore
    private let libraries: LibraryAccess?
    /// The bundle whose scope this opened, to close when another is chosen.
    private var opened: URL?

    init(store: OpenSCADBookmarkStore = OpenSCADBookmarkStore(), libraries: LibraryAccess? = nil) {
        self.store = store
        self.libraries = libraries
        if let bundle = store.resolve() { use(bundle) }
    }

    /// Checks the chosen OpenSCAD again, as it may have changed on disk.
    func refresh() async {
        guard let install else {
            status = .notChosen
            return
        }
        status = await OpenSCADCheck.status(of: install)
    }

    /// Asks where OpenSCAD is, starting at /Applications with OpenSCAD.app
    /// selected when it's there; remembers the choice and checks it.
    /// `false` if the panel was cancelled or the choice couldn't be kept.
    @discardableResult
    func choose() async -> Bool {
        let panel = NSOpenPanel()
        panel.message = "Choose OpenSCAD \(OpenSCADVersion.required)"
        panel.prompt = "Choose"
        panel.allowedContentTypes = [.application]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        // A file URL as the directory selects that file.
        panel.directoryURL = FileManager.default.fileExists(atPath: Self.usualApp.path(percentEncoded: false))
            ? Self.usualApp : Self.applications
        guard panel.runModal() == .OK, let chosen = panel.url else { return false }
        do {
            try store.save(chosen)
        } catch {
            Self.logger.error("the chosen OpenSCAD couldn't be remembered: \(error.localizedDescription, privacy: .public)")
            return false
        }
        use(store.resolve() ?? chosen)
        await refresh()
        return true
    }

    /// Forgets the chosen OpenSCAD: its bookmark, its scope and its libraries,
    /// so Render asks again.
    func forget() {
        store.forget()
        opened?.stopAccessingSecurityScopedResource()
        opened = nil
        install = nil
        status = .notChosen
        libraries?.useOpenSCAD(nil)
    }

    /// Uses `bundle` from now on: its scope opened, the last one's closed.
    private func use(_ bundle: URL) {
        opened?.stopAccessingSecurityScopedResource()
        opened = bundle.startAccessingSecurityScopedResource() ? bundle : nil
        if opened == nil { Self.logger.notice("the chosen OpenSCAD's scope didn't open") }
        install = OpenSCADInstall(bundleURL: bundle)
        libraries?.useOpenSCAD(bundle)
    }
}
