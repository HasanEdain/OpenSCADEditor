import Foundation

/// The analysis's shadowed variables as the editor's own notes, apart from
/// OpenSCAD's messages (`documentMarkers`).
nonisolated extension EditorAnalysis {

    /// A note at each noted shadow's inner name, saying what it hides, with
    /// **Rename…**, which renames the inner binding: `rename` is given its
    /// UTF-16 offset in the text analysed.
    func shadowMarkers(rename: @escaping @MainActor (Int) -> Void) -> [LineMarker] {
        let source = analysis.source
        let resolution = analysis.resolution
        return shadows.compactMap { shadow in
            guard shadow.inner.location.file == source.file,
                  let range = source.utf16Range(of: shadow.inner.nameRange) else { return nil }
            let location = range.location
            return LineMarker(location: location, kind: .note, message: resolution.note(for: shadow),
                              action: MarkerAction(title: Self.renameTitle) { rename(location) })
        }
    }

    static let renameTitle = "Rename…"
}
