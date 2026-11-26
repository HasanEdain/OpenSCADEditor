import Foundation

/// Where a `use` or `include` leads.
nonisolated enum LibraryLookup: Hashable, Sendable {
    /// The file, which the app can read.
    case found(URL)
    /// The file exists but the app may not read it until the user grants
    /// `suggesting`, the folder whose grant covers it.
    case needsAccess(URL, suggesting: URL)
    /// No folder searched holds it.
    case missing
}
