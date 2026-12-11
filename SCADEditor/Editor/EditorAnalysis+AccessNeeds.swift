import Foundation

/// The files an analysis couldn't read for want of a grant.
extension EditorAnalysis {

    /// Each file that needs access, on the document's own `use` or `include`
    /// leading to it: its own references first, then those of the files it
    /// reads through them, at any depth. Once each per line and file.
    var accessNeeds: [AccessNeed] {
        let source = analysis.source
        let references = analysis.resolution.references
        let byFile = Dictionary(grouping: references, by: \.location.file)
        var seen: Set<FileRange> = []
        var needs: [AccessNeed] = []
        for reference in byFile[source.file] ?? [] where seen.insert(reference.location).inserted {
            guard let range = source.utf16Range(of: reference.location.range) else { continue }
            let found = [reference] + Self.reached(from: reference, in: byFile, document: source.file)
            var files: Set<URL> = []
            for need in found {
                guard case .needsAccess(let file, let folder) = need.status,
                      files.insert(file).inserted else { continue }
                let by = need.location.file == source.file ? nil : need.location.file
                needs.append(AccessNeed(location: range.location, name: need.name, file: file,
                                        folder: folder, neededBy: by))
            }
        }
        return needs
    }

    /// The references in every file `reference` loads, and in the files
    /// those load, never the document's own; each file visited once, so a
    /// cycle ends.
    private static func reached(from reference: FileReference, in byFile: [SourceFileID: [FileReference]],
                                document: SourceFileID) -> [FileReference] {
        var visited: Set<SourceFileID> = [document]
        var pending = [reference]
        var found: [FileReference] = []
        while let next = pending.popLast() {
            guard case .loaded(let file) = next.status, visited.insert(file).inserted else { continue }
            let inner = byFile[file] ?? []
            found += inner
            pending += inner.reversed()
        }
        return found
    }
}
