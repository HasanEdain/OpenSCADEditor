import Foundation

/// What one `echo` printed, as OpenSCAD 2026.10.31 prints it after `ECHO: `,
/// and where: the `echo` keyword, in the file it was written in. Not a
/// problem with the file, so not a `Diagnostic`.
nonisolated struct Echo: Hashable, Sendable {

    /// What OpenSCAD prints after `ECHO: `.
    let text: String
    let file: SourceFileID
    let range: SourceRange
    let line: Int

    /// OpenSCAD's prefix for an echo's line in its output.
    static let prefix = "ECHO: "
}
