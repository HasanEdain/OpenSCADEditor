import Foundation

/// OpenSCAD's own library folder, `~/Documents/OpenSCAD/libraries`, where
/// OpenSCAD looks for libraries such as BOSL2: offered for a grant when it
/// exists, granted once a granted folder holds it.
nonisolated enum OpenSCADLibraryFolder {

    /// Its place, below the real home folder.
    static let pathFromHome = "Documents/OpenSCAD/libraries"

    static func url(home: URL = RealHome.url) -> URL {
        home.appending(path: pathFromHome, directoryHint: .isDirectory)
    }

    enum State: Equatable {
        /// There is no such folder, so nothing to offer.
        case absent
        /// It exists, and no granted folder holds it.
        case notGranted
        /// It is read through `folder`, a granted folder holding it.
        case granted(through: URL)
    }

    /// Its state, from whether it exists (`status`) and the folders granted.
    static func state(of folder: URL, status: FileStatus, granted: [URL]) -> State {
        guard status != .missing else { return .absent }
        guard let grant = granted.first(where: { LibraryResolver.contains($0, folder) }) else { return .notGranted }
        return .granted(through: grant)
    }
}
