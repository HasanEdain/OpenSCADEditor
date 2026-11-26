import Foundation

/// What loading a `use`d or `include`d file gave.
nonisolated enum LoadedSource: Sendable {
    /// Its tree, whose source knows its file, and its version.
    case loaded(LoadedFile)
    /// It exists, but the app may not read it until `suggesting` is granted.
    case needsAccess(URL, suggesting: URL)
    /// No folder searched holds it, or it couldn't be read as text.
    case missing
}
