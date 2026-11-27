import Foundation

/// How analysis reaches the files documents use and include: the loader
/// (with its parse cache) and the used-file cache, shared by every window.
nonisolated struct LibraryContext: Sendable {
    let loader: any SourceLoader
    let cache: UsedFileCache
}
