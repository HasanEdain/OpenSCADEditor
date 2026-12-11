import Foundation

/// A file a `use`, `include` or `import()` leads to that the app may not
/// read yet: where the document's own line leading to it is, the file, the
/// folder whose grant covers it, and, when the line leads to it through
/// other files, the file naming it.
nonisolated struct AccessNeed: Equatable, Sendable {
    /// The UTF-16 offset of the document's own `<…>` that leads to the file.
    let location: Int
    let name: String
    let file: URL
    let folder: URL
    /// The used or included file whose `use` or `include` names it; `nil`
    /// when the document names it itself.
    var neededBy: SourceFileID? = nil

    /// A marker's line and file, so each file is asked for once a line.
    nonisolated struct Placement: Hashable, Sendable {
        let line: Int
        let file: URL
    }

    /// What the marker says.
    var message: String {
        let by = neededBy.map { ", needed by \($0.name)," } ?? ""
        return "Can't read \(name)\(by) without access to “\(folder.lastPathComponent)”"
    }
}
