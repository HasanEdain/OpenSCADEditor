import Foundation
import Synchronization

/// Each file's tree, by path, kept while the file's version is unchanged,
/// so a library is parsed once rather than on every analysis. Shared by
/// every analysis that reads files, from any thread. Entries are never
/// dropped: they are the libraries the documents use.
nonisolated final class ParseCache: Sendable {

    private struct State {
        var files: [String: LoadedFile] = [:]
        var parses = 0
    }

    private let state = Mutex(State())

    /// The tree of the file at `path`, if it was parsed at `version`.
    func file(at path: String, version: FileVersion) -> LoadedFile? {
        state.withLock { state in
            state.files[path].flatMap { $0.version == version ? $0 : nil }
        }
    }

    /// Keeps a file just parsed, replacing any older version.
    func store(_ file: LoadedFile, at path: String) {
        state.withLock { state in
            state.files[path] = file
            state.parses += 1
        }
    }

    /// How many files were parsed and stored: for tests.
    var parses: Int { state.withLock { $0.parses } }
}
