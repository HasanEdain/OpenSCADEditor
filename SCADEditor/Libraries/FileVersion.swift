import Foundation

/// Which version of a file was read: its modification date and size. A
/// cached parse or resolution is reused only while its files' versions are
/// unchanged.
nonisolated struct FileVersion: Hashable, Sendable {
    let modified: Date
    let size: Int
}
