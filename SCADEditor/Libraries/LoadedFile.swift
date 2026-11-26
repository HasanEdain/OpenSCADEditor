import Foundation

/// A file read and parsed, and which version of it that was.
nonisolated struct LoadedFile: Sendable {
    let tree: SyntaxTree
    let version: FileVersion
}
