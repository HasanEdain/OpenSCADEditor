import Foundation

/// What one load gave, comparably: a file at a version, or why none. A
/// cached resolution is current while each of its loads gives the same.
nonisolated enum LoadOutcome: Hashable, Sendable {
    case file(SourceFileID, FileVersion)
    case unavailable(FileReference.Status)
}
