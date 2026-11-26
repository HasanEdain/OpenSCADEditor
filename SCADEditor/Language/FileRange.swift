import Foundation

/// A place in a particular file: what identifies a binding, a use or a
/// message once more than one file is in play.
nonisolated struct FileRange: Hashable, Sendable {
    let file: SourceFileID
    let range: SourceRange
}
