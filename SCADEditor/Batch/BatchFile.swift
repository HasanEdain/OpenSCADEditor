import Foundation

/// One file a batch writes: a set rendered in a format.
nonisolated struct BatchFile: Equatable, Sendable {
    /// The set's name, exactly as the set file gives it.
    let setName: String
    let format: BatchFormat
    /// The file's name in the output folder, `<set>.<extension>`.
    let fileName: String
}
