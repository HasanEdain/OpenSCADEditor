import AppKit
import UniformTypeIdentifiers
import os

/// Reads which experimental features OpenSCAD's own Preferences › Features
/// turn on, through a one-file grant of its preferences file: asked for in
/// an open panel that starts with the file selected, remembered as a
/// read-only security-scoped bookmark (`BookmarkStore`), and read once as
/// the app launches and once when granted; never watched.
@Observable
final class OpenSCADFeatureAccess {

    /// The file's name in the user's Preferences folder.
    static let fileName = "org.openscad.OpenSCAD.plist"

    /// Where OpenSCAD keeps it: the real home folder's, not the container's.
    static var preferencesFile: URL {
        RealHome.url.appending(path: "Library/Preferences/\(fileName)", directoryHint: .notDirectory)
    }

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "openscad")

    /// Where Not Now is remembered; its suffix versions what is stored.
    static let declinedKey = "openscadFeaturesDeclined.v1"

    private(set) var status: OpenSCADFeatureStatus = .notGranted
    /// Whether the user said Not Now when a render asked; Settings can
    /// still grant.
    private(set) var declined: Bool
    private let store: BookmarkStore

    /// Whether a render that needed a feature should ask for the grant.
    var shouldAsk: Bool { status == .notGranted && !declined }

    init(store: BookmarkStore = BookmarkStore(key: BookmarkStore.openSCADPreferencesKey)) {
        self.store = store
        declined = store.defaults.bool(forKey: Self.declinedKey)
        if let file = store.resolve() { read(file) }
    }

    /// Asks for OpenSCAD's preferences file, then reads it. A different
    /// file is refused with an alert rather than granted to no purpose.
    /// `true` once the features were read.
    @discardableResult
    func grant() -> Bool {
        let panel = NSOpenPanel()
        panel.message = "To use the experimental features you turn on in OpenSCAD, SCADEditor needs to read OpenSCAD’s preferences. The file is selected; choose Grant Access."
        panel.prompt = "Grant Access"
        panel.allowedContentTypes = [.propertyList]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        // A file URL as the directory selects that file.
        let file = Self.preferencesFile
        panel.directoryURL = FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
            ? file : file.deletingLastPathComponent()
        guard panel.runModal() == .OK, let chosen = panel.url else { return false }
        guard chosen.lastPathComponent == Self.fileName else {
            refuse(chosen)
            return false
        }
        do {
            try store.save(chosen)
        } catch {
            Self.logger.error("OpenSCAD's preferences couldn't be remembered: \(error.localizedDescription, privacy: .public)")
            NSAlert(error: error).runModal()
            return false
        }
        read(store.resolve() ?? chosen)
        return status.isRead
    }

    /// Remembers Not Now, so renders stop asking.
    func decline() {
        declined = true
        store.defaults.set(true, forKey: Self.declinedKey)
    }

    /// Forgets the grant; renders use no experimental features.
    func forget() {
        store.forget()
        status = .notGranted
    }

    private func read(_ file: URL) {
        let accessing = file.startAccessingSecurityScopedResource()
        defer { if accessing { file.stopAccessingSecurityScopedResource() } }
        do {
            let features = try OpenSCADFeatures(propertyList: Data(contentsOf: file))
            status = .read(features)
            Self.logger.notice("OpenSCAD features read: \(features.enabled.joined(separator: ","), privacy: .public)")
            if !features.unreadable.isEmpty {
                Self.logger.notice("OpenSCAD features not Boolean, left off: \(features.unreadable.joined(separator: ","), privacy: .public)")
            }
        } catch let error as OpenSCADFeatures.ReadError {
            Self.logger.error("OpenSCAD's preferences aren't readable as settings: \(String(describing: error), privacy: .public)")
            status = .unreadable(reason: "not a settings file")
        } catch {
            Self.logger.error("OpenSCAD's preferences unread (scope \(accessing, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            status = .unreadable(reason: error.localizedDescription)
        }
    }

    private func refuse(_ chosen: URL) {
        let alert = NSAlert()
        alert.messageText = "“\(chosen.lastPathComponent)” isn’t OpenSCAD’s preferences."
        alert.informativeText = "Choose “\(Self.fileName)” in your Preferences folder."
        alert.runModal()
    }
}
