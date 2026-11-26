import Foundation
import os

/// Loads `use`d and `include`d files from disk, found as OpenSCAD finds them
/// (`LibraryResolver`), parsing each only when its version changes
/// (`ParseCache`). The granted folders' scopes must be open.
nonisolated struct FileSourceLoader: SourceLoader {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    let resolver: LibraryResolver
    let cache: ParseCache

    init(resolver: LibraryResolver, cache: ParseCache = ParseCache()) {
        self.resolver = resolver
        self.cache = cache
    }

    func load(_ name: String, from file: SourceFileID) -> LoadedSource {
        switch resolver.resolve(name, from: file.path.map { URL(filePath: $0) }) {
        case .found(let url):
            return read(url)
        case .needsAccess(let url, let folder):
            return .needsAccess(url, suggesting: folder)
        case .missing:
            return .missing
        }
    }

    /// The file at `url`, from the cache while its version is the one
    /// parsed. The version is read first, so a file changed while it is
    /// being read is parsed again next time.
    private func read(_ url: URL) -> LoadedSource {
        let path = url.path(percentEncoded: false)
        do {
            let values = try url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            guard let modified = values.contentModificationDate, let size = values.fileSize else {
                Self.logger.error("a library has no modification date or size")
                return .missing
            }
            let version = FileVersion(modified: modified, size: size)
            if let cached = cache.file(at: path, version: version) { return .loaded(cached) }
            let text = try String(contentsOf: url, encoding: .utf8)
            let file = LoadedFile(tree: Parser.parse(SourceText(text, file: SourceFileID(url))), version: version)
            cache.store(file, at: path)
            return .loaded(file)
        } catch {
            Self.logger.error("couldn't read a library: \(error.localizedDescription, privacy: .public)")
            return .missing
        }
    }
}
