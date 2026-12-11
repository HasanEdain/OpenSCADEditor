import Foundation

/// The folders OpenSCAD 2026.10.31 searches for a `use` or `include`, after
/// the folder of the file holding it, in order (checked by running it):
/// `OPENSCADPATH`'s folders, then the user library, then OpenSCAD's own
/// libraries. (The last two hold identical MCAD here, so their order is the
/// manual's, unverified.)
nonisolated struct LibrarySearchPath: Sendable {

    /// The user library below the home folder, as OpenSCAD's `--info` reports.
    static let userLibrary = "Documents/OpenSCAD/libraries"
    /// OpenSCAD's own libraries inside its app bundle.
    static let bundledLibraries = "Contents/Resources/libraries"
    static let environmentVariable = "OPENSCADPATH"

    let folders: [URL]

    init(folders: [URL]) {
        self.folders = folders
    }

    /// The search path OpenSCAD uses when this app runs it: the app's own
    /// `OPENSCADPATH` (a launched app rarely has one), the user library in
    /// the real home folder (in the sandbox `HOME` is the container), and the
    /// located OpenSCAD's libraries.
    init(environment: [String: String] = ProcessInfo.processInfo.environment,
         home: URL = RealHome.url, openscad bundle: URL?) {
        let fromEnvironment = (environment[Self.environmentVariable] ?? "").split(separator: ":")
            .map { URL(filePath: String($0), directoryHint: .isDirectory) }
        let user = home.appending(path: Self.userLibrary, directoryHint: .isDirectory)
        let bundled = bundle.map { $0.appending(path: Self.bundledLibraries, directoryHint: .isDirectory) }
        folders = fromEnvironment + [user] + (bundled.map { [$0] } ?? [])
    }

    /// The search path as `OPENSCADPATH` for OpenSCAD run from the sandbox,
    /// so it looks where the editor looks: its own default user library is
    /// below `HOME`, the container, where nothing is.
    var environment: [String: String] {
        [Self.environmentVariable: folders.map { $0.path(percentEncoded: false) }.joined(separator: ":")]
    }
}
