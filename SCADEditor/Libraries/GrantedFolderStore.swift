import Foundation
import os

/// The folders the user granted, so the app can read the files models
/// `use` and `include` (`ENGINEERING_LOCAL.md`): read-only security-scoped
/// bookmarks in the app's key-value storage, kept across launches.
struct GrantedFolderStore {

    /// The storage key; its suffix versions what is stored under it.
    static let key = "grantedFolders.v1"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "libraries")

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Every granted folder, as a security-scoped URL to open before reading
    /// inside it. A bookmark that no longer resolves is logged and dropped; a
    /// stale one is written again.
    func folders() -> [URL] {
        var kept: [Data] = []
        var urls: [URL] = []
        for data in stored() {
            do {
                let (url, isStale) = try SecurityScopedBookmark.url(from: data)
                kept.append(isStale ? (try? SecurityScopedBookmark.refreshed(url)) ?? data : data)
                urls.append(url)
            } catch {
                Self.logger.error("granted folder dropped: \(error.localizedDescription, privacy: .public)")
            }
        }
        if kept != stored() { defaults.set(kept, forKey: Self.key) }
        return urls
    }

    /// Remembers `folder`, which must come from an open panel. A folder
    /// already granted, or inside one, adds nothing.
    func add(_ folder: URL) throws {
        let existing = folders()
        guard !existing.contains(where: { LibraryResolver.contains($0, folder) }) else { return }
        defaults.set(stored() + [try SecurityScopedBookmark.data(for: folder)], forKey: Self.key)
    }

    /// Forgets `folder`; a folder not granted changes nothing.
    func remove(_ folder: URL) {
        let target = folder.standardizedFileURL.path(percentEncoded: false)
        let kept = stored().filter { data in
            (try? SecurityScopedBookmark.url(from: data))?.url.standardizedFileURL.path(percentEncoded: false) != target
        }
        defaults.set(kept, forKey: Self.key)
    }

    private func stored() -> [Data] {
        defaults.array(forKey: Self.key) as? [Data] ?? []
    }
}
