import Foundation
import os

/// The app's access to the files models use: the granted folders' scopes,
/// opened at launch and kept open while the app runs, and one
/// `LibraryContext` for every window, searching as OpenSCAD searches.
/// OpenSCAD's own libraries join the search once `openscad-locate` knows
/// where OpenSCAD is.
@Observable
final class LibraryAccess {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    let context: LibraryContext
    /// The granted folders whose scopes are open.
    private(set) var openFolders: [URL] = []

    init(store: GrantedFolderStore = GrantedFolderStore()) {
        let resolver = LibraryResolver(searchPath: LibrarySearchPath(openscad: nil))
        context = LibraryContext(loader: FileSourceLoader(resolver: resolver), cache: UsedFileCache())
        for folder in store.folders() {
            if folder.startAccessingSecurityScopedResource() {
                openFolders.append(folder)
            } else {
                Self.logger.error("a granted folder's scope didn't open")
            }
        }
    }
}
