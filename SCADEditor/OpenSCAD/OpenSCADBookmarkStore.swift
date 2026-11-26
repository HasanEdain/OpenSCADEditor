import Foundation
import os

/// Remembers the OpenSCAD the user located, across launches, as a read-only
/// security-scoped bookmark in the app's key-value storage.
struct OpenSCADBookmarkStore {

    /// The storage key; its suffix versions what is stored under it.
    static let key = "openscadBookmark.v1"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "openscad")

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Saves a bookmark to `url`, which must come from an open panel (or be
    /// otherwise reachable), so its security scope can be recorded.
    func save(_ url: URL) throws {
        defaults.set(try SecurityScopedBookmark.data(for: url), forKey: Self.key)
    }

    /// The saved location as a security-scoped URL, or `nil` if none is saved
    /// or it can't be resolved. A stale bookmark is rewritten.
    func resolve() -> URL? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        do {
            let (url, isStale) = try SecurityScopedBookmark.url(from: data)
            if isStale { refresh(url) }
            return url
        } catch {
            Self.logger.error("bookmark unresolved: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    func forget() {
        defaults.removeObject(forKey: Self.key)
    }

    private func refresh(_ url: URL) {
        do {
            defaults.set(try SecurityScopedBookmark.refreshed(url), forKey: Self.key)
        } catch {
            Self.logger.error("stale bookmark kept: \(error.localizedDescription, privacy: .public)")
        }
    }
}
