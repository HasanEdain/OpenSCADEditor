import Foundation
import os

/// Loads `use`d and `include`d files from disk, found as OpenSCAD finds them
/// (`LibraryResolver`). The granted folders' scopes must be open.
nonisolated struct FileSourceLoader: SourceLoader {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    let resolver: LibraryResolver

    func load(_ name: String, from file: SourceFileID) -> LoadedSource {
        switch resolver.resolve(name, from: file.path.map { URL(filePath: $0) }) {
        case .found(let url):
            do {
                return .loaded(SourceText(try String(contentsOf: url, encoding: .utf8), file: SourceFileID(url)))
            } catch {
                Self.logger.error("couldn't read a library as UTF-8: \(error.localizedDescription, privacy: .public)")
                return .missing
            }
        case .needsAccess(let url, let folder):
            return .needsAccess(url, suggesting: folder)
        case .missing:
            return .missing
        }
    }
}
