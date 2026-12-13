import Foundation

/// Where a model was last exported: a read-write security-scoped bookmark
/// to the file chosen in the save panel, and the path it was chosen at.
/// The bookmark follows the file wherever it goes, the Trash included, and
/// turns stale on every atomic replace (`Spikes/ExportBookmark.md`), so it
/// stands for the destination only while it resolves to that same path.
nonisolated struct ExportedFile: Codable, Equatable, Sendable {

    let bookmark: Data
    /// The standardized path the file was chosen at.
    let path: String

    /// Resolves a bookmark to a security-scoped URL; throws when the file is gone.
    typealias Resolver = @Sendable (Data) throws -> URL

    static let resolver: Resolver = { data in
        var isStale = false
        return try URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil,
                       bookmarkDataIsStale: &isStale)
    }

    /// The file to replace, or `nil` when it was moved (the Trash included)
    /// or deleted and has to be chosen again.
    func destination(resolve: Resolver = resolver) -> URL? {
        guard let url = try? resolve(bookmark), url.standardizedFileURL.path == path else { return nil }
        return url
    }

    /// The remembered form of `url`, which must be reachable now.
    static func remembering(_ url: URL) throws -> ExportedFile {
        let bookmark = try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
        return ExportedFile(bookmark: bookmark, path: url.standardizedFileURL.path)
    }
}
