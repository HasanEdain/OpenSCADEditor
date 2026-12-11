import Foundation
import os

/// Loads `use`d and `include`d files from disk, found as OpenSCAD finds them
/// (`LibraryResolver`), parsing each only when its version changes
/// (`ParseCache`). The granted folders' scopes must be open.
nonisolated struct FileSourceLoader: SourceLoader {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    let resolver: LibraryResolver
    let cache: ParseCache
    /// How a file's version is found; `version(of:)` but for tests.
    let versionOf: @Sendable (URL) -> FileVersion?

    init(resolver: LibraryResolver, cache: ParseCache = ParseCache(),
         versionOf: @escaping @Sendable (URL) -> FileVersion? = FileSourceLoader.version(of:)) {
        self.resolver = resolver
        self.cache = cache
        self.versionOf = versionOf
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
    /// being read is parsed again next time. A file whose version can't be
    /// read (a cloud file not downloaded yet has no size) is read and parsed
    /// anyway, uncached: it exists, so it is never reported missing.
    private func read(_ url: URL) -> LoadedSource {
        let path = url.path(percentEncoded: false)
        do {
            let version = versionOf(url)
            if let version, let cached = cache.file(at: path, version: version) { return .loaded(cached) }
            let text = try String(contentsOf: url, encoding: .utf8)
            let tree = Parser.parse(SourceText(text, file: SourceFileID(url)))
            guard let version else {
                Self.logger.notice("a library's version is unknown; read without caching")
                return .loaded(LoadedFile(tree: tree, version: Self.unknownVersion(text)))
            }
            let file = LoadedFile(tree: tree, version: version)
            cache.store(file, at: path)
            return .loaded(file)
        } catch {
            Self.logger.error("couldn't read a library: \(error.localizedDescription, privacy: .public)")
            return .missing
        }
    }

    /// The file's bytes, through the granted folders' open scopes. A folder
    /// reads as no bytes, as OpenSCAD reads one.
    func contents(of url: URL) -> FileContents {
        if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true { return .read(Data()) }
        do {
            return .read(try Data(contentsOf: url))
        } catch {
            switch FileStatus.of(url) {
            case .needsAccess: return .needsAccess
            case .missing: return .missing
            case .readable:
                Self.logger.error("an imported file opened but couldn't be read: \(error.localizedDescription, privacy: .public)")
                return .missing
            }
        }
    }

    /// The file's modification date and size; `nil` when either is unknown.
    static func version(of url: URL) -> FileVersion? {
        guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
              let modified = values.contentModificationDate, let size = values.fileSize else { return nil }
        return FileVersion(modified: modified, size: size)
    }

    /// A version for a file read without one: never equal to a real one
    /// (its size is negative), and the same only while the text's length
    /// is, so a cached resolution that read it is rechecked once a real
    /// version is known or the length changes.
    static func unknownVersion(_ text: String) -> FileVersion {
        FileVersion(modified: .distantPast, size: -text.utf8.count - 1)
    }
}
