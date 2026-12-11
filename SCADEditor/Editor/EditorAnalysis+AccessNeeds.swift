import Foundation

/// The files an analysis couldn't read for want of a grant.
extension EditorAnalysis {

    /// Each file that needs access, on the document's own line leading to
    /// it: a `use` or `include`, then those of the files it reads through
    /// them, at any depth; then each `import()` evaluation couldn't read,
    /// on its call or on the document's line leading to the file holding
    /// the call. Once each per line and file.
    var accessNeeds: [AccessNeed] {
        let source = analysis.source
        let references = analysis.resolution.references
        let byFile = Dictionary(grouping: references, by: \.location.file)
        var seen: Set<FileRange> = []
        var needs: [AccessNeed] = []
        var placed: Set<AccessNeed.Placement> = []
        /// Each document reference's place and the files reached through it.
        var lines: [(location: Int, line: Int, files: Set<SourceFileID>)] = []
        for reference in byFile[source.file] ?? [] where seen.insert(reference.location).inserted {
            guard let range = source.utf16Range(of: reference.location.range),
                  let line = source.position(of: reference.location.range.start)?.line else { continue }
            let reached = Self.reached(from: reference, in: byFile, document: source.file)
            lines.append((range.location, line, reached.files))
            for need in [reference] + reached.references {
                guard case .needsAccess(let file, let folder) = need.status,
                      placed.insert(AccessNeed.Placement(line: line, file: file)).inserted else { continue }
                let by = need.location.file == source.file ? nil : need.location.file
                needs.append(AccessNeed(location: range.location, name: need.name, file: file,
                                        folder: folder, neededBy: by))
            }
        }
        for unread in evaluation.unreadImports {
            let inDocument = unread.location.file == source.file
            let place: (location: Int, line: Int)? = if inDocument {
                source.utf16Range(of: unread.location.range).flatMap { range in
                    source.position(of: unread.location.range.start).map { (range.location, $0.line) }
                }
            } else {
                lines.first { $0.files.contains(unread.location.file) }.map { ($0.location, $0.line) }
            }
            guard let place,
                  placed.insert(AccessNeed.Placement(line: place.line, file: unread.file)).inserted else { continue }
            let location = place.location
            needs.append(AccessNeed(location: location, name: unread.name, file: unread.file,
                                    folder: Self.folder(granting: unread.file, to: source.file),
                                    neededBy: inDocument ? nil : unread.location.file))
        }
        return needs
    }

    /// The one grant covering both the document and `file`: the lowest
    /// folder holding both, or `file`'s own folder for an unsaved document.
    private static func folder(granting file: URL, to document: SourceFileID) -> URL {
        guard let path = document.path else { return file.deletingLastPathComponent() }
        return LibraryResolver.commonFolder(URL(filePath: path).deletingLastPathComponent(), file)
    }

    /// The references in every file `reference` loads, and in the files
    /// those load, never the document's own, with the files visited; each
    /// file visited once, so a cycle ends.
    private static func reached(from reference: FileReference, in byFile: [SourceFileID: [FileReference]],
                                document: SourceFileID) -> (references: [FileReference], files: Set<SourceFileID>) {
        var visited: Set<SourceFileID> = [document]
        var pending = [reference]
        var found: [FileReference] = []
        while let next = pending.popLast() {
            guard case .loaded(let file) = next.status, visited.insert(file).inserted else { continue }
            let inner = byFile[file] ?? []
            found += inner
            pending += inner.reversed()
        }
        visited.remove(document)
        return (found, visited)
    }
}
