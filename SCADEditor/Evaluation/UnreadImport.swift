import Foundation

/// A file `import()` couldn't read for want of a grant: the name as
/// written, the file it leads to, and the call, in the file holding it.
nonisolated struct UnreadImport: Equatable, Sendable {
    let name: String
    let file: URL
    let location: FileRange
}
