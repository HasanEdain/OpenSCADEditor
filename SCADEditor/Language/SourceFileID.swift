import Foundation

/// Which file a source is: its path, or `unsaved` for a document not yet
/// saved. Part of every name's and message's identity, so a library's names
/// and the document's can't collide (`ENGINEERING_LOCAL.md`).
nonisolated struct SourceFileID: Hashable, Sendable, CustomStringConvertible {

    /// The standardized path; `nil` for an unsaved document.
    let path: String?

    static let unsaved = SourceFileID(path: nil)

    private init(path: String?) {
        self.path = path
    }

    init(_ url: URL) {
        path = url.standardizedFileURL.path(percentEncoded: false)
    }

    /// The file's name, as OpenSCAD's messages give it.
    var name: String {
        path.map { ($0 as NSString).lastPathComponent } ?? "untitled"
    }

    /// The file's path from `document`'s folder, as OpenSCAD's messages name
    /// another file (`sub/c.scad`, `../lib/f.scad`); its name when either
    /// is unsaved.
    func path(from document: SourceFileID) -> String {
        guard let path, let documentPath = document.path else { return name }
        let folder = URL(filePath: documentPath).deletingLastPathComponent().pathComponents
        let target = URL(filePath: path).pathComponents
        let shared = zip(folder, target).prefix { $0 == $1 }.count
        let up = Array(repeating: "..", count: folder.count - shared)
        return (up + target.dropFirst(shared)).joined(separator: "/")
    }

    var description: String { name }
}
