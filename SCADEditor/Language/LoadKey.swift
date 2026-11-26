import Foundation

/// A `<name>` looked for from one file: the same name can lead to different
/// files from different folders.
nonisolated struct LoadKey: Hashable, Sendable {
    let name: String
    let file: SourceFileID
}
