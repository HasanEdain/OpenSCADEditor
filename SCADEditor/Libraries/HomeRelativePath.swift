import Foundation

/// How a folder is shown to the user: from the home folder as `~/…` when
/// inside it, otherwise its full path, so a granted `lib` reads as the
/// project's `lib` it is (decided in `onboarding-rows`).
nonisolated enum HomeRelativePath {

    static func text(for folder: URL, home: URL = RealHome.url) -> String {
        let homeParts = home.standardizedFileURL.pathComponents
        let parts = folder.standardizedFileURL.pathComponents
        guard parts.count >= homeParts.count, Array(parts.prefix(homeParts.count)) == homeParts else {
            return folder.standardizedFileURL.path(percentEncoded: false).trimmingTrailingSlash
        }
        let inside = parts.dropFirst(homeParts.count)
        return inside.isEmpty ? "~" : "~/" + inside.joined(separator: "/")
    }
}

nonisolated private extension String {
    /// Without a final `/`, except for the root folder itself.
    var trimmingTrailingSlash: String {
        count > 1 && hasSuffix("/") ? String(dropLast()) : self
    }
}
