import Foundation

/// An analysis's messages and echoes as line markers.
nonisolated extension EditorAnalysis {

    /// The messages about the document's own file, then what its own code
    /// echoed, each at the UTF-16 offset of where it starts in the text
    /// analysed, with its cause and whether evaluation found it; the same
    /// message or echo at the same place once. One from another file (a
    /// library the document uses) isn't shown here.
    var documentMarkers: [LineMarker] {
        var seen: Set<Diagnostic> = []
        return markers(analysis.diagnostics, stage: .analysis, seen: &seen)
            + markers(evaluation.diagnostics, stage: .evaluation, seen: &seen) + echoMarkers
    }

    /// What `MarkerSettling` needs to know of `analysis`, beside its markers:
    /// each statement not yet closed, and where each syntax error's cause is.
    static func settling(of analysis: DocumentAnalysis) -> MarkerSettling.Context {
        let source = analysis.source
        var open: [NSRange] = []
        analysis.tree.root.walk { node in
            // Text the parser couldn't read as anything yet (`cub`) is open too.
            let isOpen = node.isStatement ? !node.isClosed : node.kind == .error && !node.isMissing
            guard isOpen, let range = source.utf16Range(of: node.range) else { return }
            open.append(range)
        }
        let causes = analysis.tree.diagnostics.compactMap { source.utf16Offset(of: $0.cause ?? $0.range.start) }
        return MarkerSettling.Context(openStatements: open, syntaxCauses: causes)
    }

    private func markers(_ diagnostics: [Diagnostic], stage: LineMarker.Stage,
                         seen: inout Set<Diagnostic>) -> [LineMarker] {
        let source = analysis.source
        return diagnostics.compactMap { diagnostic in
            guard diagnostic.file == source.file, seen.insert(diagnostic).inserted,
                  let range = source.utf16Range(of: diagnostic.range) else { return nil }
            let cause = diagnostic.cause.flatMap(source.utf16Offset(of:))
            return LineMarker(location: range.location, kind: LineMarker.Kind(diagnostic.severity),
                              message: diagnostic.message, cause: cause, stage: stage)
        }
    }

    private var echoMarkers: [LineMarker] {
        let source = analysis.source
        var echoed: Set<Echo> = []
        return evaluation.echoes.compactMap { echo in
            guard echo.file == source.file, echoed.insert(echo).inserted,
                  let range = source.utf16Range(of: echo.range) else { return nil }
            return LineMarker(location: range.location, kind: .echo, message: echo.text, stage: .evaluation)
        }
    }
}
