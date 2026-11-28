import Foundation
import os

/// The app's access to the files models use: the granted folders, each
/// opened through its saved bookmark at launch or when granted and kept open
/// while the app runs; granted and removed here; and one `LibraryContext`
/// for every window, searching as OpenSCAD searches. OpenSCAD's own
/// libraries join the search once `openscad-locate` knows where it is.
@Observable
final class LibraryAccess {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    let context: LibraryContext
    /// Every granted folder, as its bookmark resolves, listed in Settings
    /// whether or not its scope opened (a failure is logged).
    private(set) var grantedFolders: [URL] = []
    /// Counts the changes to what may be read, so documents analyse again.
    private(set) var grantsVersion = 0
    private let store: GrantedFolderStore
    /// The folders whose scopes this opened, to close when removed.
    private var opened: [URL] = []

    init(store: GrantedFolderStore = GrantedFolderStore()) {
        self.store = store
        let resolver = LibraryResolver(searchPath: LibrarySearchPath(openscad: nil))
        context = LibraryContext(loader: FileSourceLoader(resolver: resolver), cache: UsedFileCache())
        reload()
    }

    /// Remembers `folder`, chosen in an open panel, and reads inside it from
    /// now on, through its saved bookmark. A folder inside one already
    /// granted adds nothing.
    func grant(_ folder: URL) throws {
        try store.add(folder)
        reload()
        grantsVersion += 1
    }

    /// Forgets `folder` and stops reading inside it.
    func revoke(_ folder: URL) {
        store.remove(folder)
        let target = folder.standardizedFileURL
        for url in opened where url.standardizedFileURL == target {
            url.stopAccessingSecurityScopedResource()
        }
        opened.removeAll { $0.standardizedFileURL == target }
        reload()
        grantsVersion += 1
    }

    /// Lists the stored grants and opens any not open yet.
    private func reload() {
        grantedFolders = store.folders()
        let open = Set(opened.map(\.standardizedFileURL))
        for folder in grantedFolders where !open.contains(folder.standardizedFileURL) {
            if folder.startAccessingSecurityScopedResource() {
                opened.append(folder)
            } else {
                Self.logger.error("a granted folder's scope didn't open")
            }
        }
    }
}
