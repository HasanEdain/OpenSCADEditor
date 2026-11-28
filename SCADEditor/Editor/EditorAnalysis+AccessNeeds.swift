import Foundation

/// The files an analysis couldn't read for want of a grant.
extension EditorAnalysis {

    /// Each `use` and `include` in the document's own file whose file needs
    /// access, once each.
    var accessNeeds: [AccessNeed] {
        let source = analysis.source
        var seen: Set<FileRange> = []
        return analysis.resolution.references.compactMap { reference in
            guard reference.location.file == source.file, seen.insert(reference.location).inserted,
                  case .needsAccess(let file, let folder) = reference.status,
                  let range = source.utf16Range(of: reference.location.range) else { return nil }
            return AccessNeed(location: range.location, name: reference.name, file: file, folder: folder)
        }
    }
}
