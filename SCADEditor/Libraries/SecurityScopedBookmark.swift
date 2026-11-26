import Foundation

/// Read-only security-scoped bookmarks: how the app remembers, across
/// launches, a file or folder the user granted through an open panel. No
/// entitlement is needed for read-only ones (`Spikes/RenderCLI.md`).
nonisolated enum SecurityScopedBookmark {

    /// A bookmark to `url`, which must be reachable now (from an open panel,
    /// or with its scope open), so its scope can be recorded.
    static func data(for url: URL) throws -> Data {
        try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                             includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    /// The bookmarked location, and whether the bookmark is stale and should
    /// be written again.
    static func url(from data: Data) throws -> (url: URL, isStale: Bool) {
        var isStale = false
        let url = try URL(resolvingBookmarkData: data, options: .withSecurityScope,
                          relativeTo: nil, bookmarkDataIsStale: &isStale)
        return (url, isStale)
    }

    /// A fresh bookmark for a stale one's `url`, made with its scope open.
    static func refreshed(_ url: URL) throws -> Data {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        return try data(for: url)
    }
}
