import Foundation

/// Finds the file a `use` or `include` names as OpenSCAD 2026.10.31 does:
/// in the folder of the file holding the statement, then each folder of the
/// search path; the first that holds it wins, readable or not, since that
/// is the file OpenSCAD outside the sandbox would read. An absolute path is
/// looked for only where it says.
nonisolated struct LibraryResolver: Sendable {

    let searchPath: LibrarySearchPath
    /// How a file's status is found; `FileStatus.of` but for tests.
    let status: @Sendable (URL) -> FileStatus

    init(searchPath: LibrarySearchPath, status: @escaping @Sendable (URL) -> FileStatus = FileStatus.of) {
        self.searchPath = searchPath
        self.status = status
    }

    /// Where `name` (the text between `<` and `>`) leads from `file`.
    func resolve(_ name: String, from file: URL) -> LibraryLookup {
        let documentFolder = file.deletingLastPathComponent()
        if name.hasPrefix("/") {
            let target = URL(filePath: name).standardizedFileURL
            return lookup(target, suggesting: target.deletingLastPathComponent())
        }
        let candidates = [(documentFolder, Self.commonFolder(documentFolder, documentFolder.appending(path: name)))]
            + searchPath.folders.map { ($0, $0) }
        for (folder, suggestion) in candidates {
            let target = folder.appending(path: name).standardizedFileURL
            switch lookup(target, suggesting: suggestion.standardizedFileURL) {
            case .missing: continue
            case let found: return found
            }
        }
        return .missing
    }

    private func lookup(_ target: URL, suggesting folder: URL) -> LibraryLookup {
        switch status(target) {
        case .readable: .found(target)
        case .needsAccess: .needsAccess(target, suggesting: folder)
        case .missing: .missing
        }
    }

    /// The lowest folder holding both `folder` and `target`'s folder: the
    /// one grant that covers the document and the file it reaches for.
    static func commonFolder(_ folder: URL, _ target: URL) -> URL {
        let a = folder.standardizedFileURL.pathComponents
        let b = target.standardizedFileURL.deletingLastPathComponent().pathComponents
        let shared = zip(a, b).prefix { $0 == $1 }.map(\.0)
        return shared.dropFirst().reduce(URL(filePath: "/", directoryHint: .isDirectory)) {
            $0.appending(path: $1, directoryHint: .isDirectory)
        }
    }

    /// Whether `inner` is `outer` or inside it.
    static func contains(_ outer: URL, _ inner: URL) -> Bool {
        let o = outer.standardizedFileURL.pathComponents
        let i = inner.standardizedFileURL.pathComponents
        return i.count >= o.count && Array(i.prefix(o.count)) == o
    }
}
