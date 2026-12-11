import Foundation
import os

/// Remembers one location the user granted through an open panel, across
/// launches, as a read-only security-scoped bookmark in the app's key-value
/// storage: the OpenSCAD they located, or OpenSCAD's preferences file.
struct BookmarkStore {

    /// The chosen OpenSCAD app (`OpenSCADLocator`).
    static let openSCADKey = "openscadBookmark.v1"
    /// OpenSCAD's own preferences file (`OpenSCADFeatureAccess`).
    static let openSCADPreferencesKey = "openscadPreferencesBookmark.v1"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "bookmarks")

    /// The storage key; its suffix versions what is stored under it.
    let key: String
    let defaults: UserDefaults

    init(key: String, defaults: UserDefaults = .standard) {
        self.key = key
        self.defaults = defaults
    }

    /// Saves a bookmark to `url`, which must come from an open panel (or be
    /// otherwise reachable), so its security scope can be recorded.
    func save(_ url: URL) throws {
        defaults.set(try SecurityScopedBookmark.data(for: url), forKey: key)
    }

    /// The saved location as a security-scoped URL, or `nil` if none is saved
    /// or it can't be resolved. A stale bookmark is rewritten.
    func resolve() -> URL? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            let (url, isStale) = try SecurityScopedBookmark.url(from: data)
            if isStale {
                Self.logger.notice("bookmark stale, rewriting: \(key, privacy: .public)")
                refresh(url)
            }
            return url
        } catch {
            Self.logger.error("bookmark unresolved (\(key, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    func forget() {
        defaults.removeObject(forKey: key)
    }

    private func refresh(_ url: URL) {
        do {
            defaults.set(try SecurityScopedBookmark.refreshed(url), forKey: key)
        } catch {
            Self.logger.error("stale bookmark kept (\(key, privacy: .public)): \(error.localizedDescription, privacy: .public)")
        }
    }
}
