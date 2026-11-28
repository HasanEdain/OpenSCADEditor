import Foundation

/// An analysis's messages and echoes as line markers.
nonisolated extension EditorAnalysis {

    /// The messages about the document's own file, then what its own code
    /// echoed, each at the UTF-16 offset of where it starts in the text
    /// analysed; the same message or echo at the same place once. One from
    /// another file (a library the document uses) isn't shown here.
    var documentMarkers: [LineMarker] {
        let source = analysis.source
        var seen: Set<Diagnostic> = []
        let messages = diagnostics.compactMap { diagnostic -> LineMarker? in
            guard diagnostic.file == source.file, seen.insert(diagnostic).inserted,
                  let range = source.utf16Range(of: diagnostic.range) else { return nil }
            return LineMarker(location: range.location, kind: LineMarker.Kind(diagnostic.severity),
                              message: diagnostic.message)
        }
        var echoed: Set<Echo> = []
        let echoes = evaluation.echoes.compactMap { echo -> LineMarker? in
            guard echo.file == source.file, echoed.insert(echo).inserted,
                  let range = source.utf16Range(of: echo.range) else { return nil }
            return LineMarker(location: range.location, kind: .echo, message: echo.text)
        }
        return messages + echoes
    }
}
