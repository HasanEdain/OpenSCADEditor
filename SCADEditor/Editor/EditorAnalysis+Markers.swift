import Foundation

/// An analysis's messages as line markers.
extension EditorAnalysis {

    /// The messages about the document's own file, each at the UTF-16 offset
    /// of where it starts in the text analysed; the same message at the
    /// same place once. A message from another file (a library the document
    /// uses) isn't shown here.
    var documentMarkers: [LineMarker] {
        let source = analysis.source
        var seen: Set<Diagnostic> = []
        return diagnostics.compactMap { diagnostic in
            guard diagnostic.file == source.file, seen.insert(diagnostic).inserted,
                  let range = source.utf16Range(of: diagnostic.range) else { return nil }
            return LineMarker(location: range.location, severity: diagnostic.severity, message: diagnostic.message)
        }
    }
}
