import Foundation

/// A `use` or `include` statement, and what came of loading its file.
nonisolated struct FileReference: Hashable, Sendable {

    enum Kind: Hashable, Sendable {
        case use, include
    }

    enum Status: Hashable, Sendable {
        /// Read and resolved.
        case loaded(SourceFileID)
        /// Resolved without a loader, so the file wasn't looked for.
        case notLoaded
        /// It exists, but reading it needs `suggesting` granted.
        case needsAccess(URL, suggesting: URL)
        /// No folder searched holds it.
        case missing
        /// An `include` of a file already being included around it, which
        /// OpenSCAD refuses as if it were missing.
        case refused

        /// Whether the file's names are unknown to the resolution, so they
        /// may exist and a use of them isn't reported.
        var isUnread: Bool {
            switch self {
            case .notLoaded, .needsAccess: true
            case .loaded, .missing, .refused: false
            }
        }
    }

    let kind: Kind
    /// The text between `<` and `>`.
    let name: String
    /// The `<…>` token.
    let location: FileRange
    let status: Status
}
