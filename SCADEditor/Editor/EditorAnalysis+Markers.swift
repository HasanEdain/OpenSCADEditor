import Foundation

/// An analysis's messages and echoes as line markers.
nonisolated extension EditorAnalysis {

    /// The messages about the document's own file, then what its own code
    /// echoed, each at the UTF-16 offset of where it starts in the text
    /// analysed, with its cause and whether evaluation found it; the same
    /// message or echo at the same place once, counting how many times it
    /// came (a loop's pass each). A message analysis and evaluation both
    /// find is one marker, analysis's, with the larger count: evaluation's
    /// when a loop ran it. One from another file (a library the document
    /// uses) isn't shown here.
    var documentMarkers: [LineMarker] { documentMarkers(renameApart: nil) }

    /// As `documentMarkers`, each overwrite warning with **Rename…**, which
    /// renames the variable apart there: `renameApart` is given the
    /// overwrite's UTF-16 offset in the text analysed.
    func documentMarkers(renameApart: (@MainActor (Int) -> Void)?) -> [LineMarker] {
        var merged = markers(analysis.diagnostics, stage: .analysis, renameApart: renameApart)
        var index = Dictionary(merged.enumerated().map { ($1.diagnostic, $0) }, uniquingKeysWith: { first, _ in first })
        for found in markers(evaluation.diagnostics, stage: .evaluation, renameApart: nil) {
            if let at = index[found.diagnostic] {
                merged[at].marker.count = max(merged[at].marker.count, found.marker.count)
            } else {
                index[found.diagnostic] = merged.count
                merged.append(found)
            }
        }
        return merged.map(\.marker) + echoMarkers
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

    /// One stage's messages as markers, each with the diagnostic it shows, a repeat counted.
    private func markers(_ diagnostics: [Diagnostic], stage: LineMarker.Stage,
                         renameApart: (@MainActor (Int) -> Void)?) -> [(diagnostic: Diagnostic, marker: LineMarker)] {
        let source = analysis.source
        // The overwrites: each later assignment of a group, where OpenSCAD's warning is.
        let overwrites = Set(analysis.resolution.assignmentGroups.values.flatMap { $0.dropFirst() }
            .filter { $0.file == source.file }.map(\.range))
        var shown: [(diagnostic: Diagnostic, marker: LineMarker)] = []
        var index: [Diagnostic: Int] = [:]
        for diagnostic in diagnostics where diagnostic.file == source.file {
            // Again in this list: a repeat, counted.
            if let at = index[diagnostic] {
                shown[at].marker.count += 1
                continue
            }
            guard let range = source.utf16Range(of: diagnostic.range) else { continue }
            let cause = diagnostic.cause.flatMap(source.utf16Offset(of:))
            let location = range.location
            let action = renameApart.flatMap { rename in
                overwrites.contains(diagnostic.range) && diagnostic.severity == .warning
                    ? MarkerAction(title: Self.renameTitle) { rename(location) } : nil
            }
            index[diagnostic] = shown.count
            shown.append((diagnostic, LineMarker(location: location, kind: LineMarker.Kind(diagnostic.severity),
                                                 message: diagnostic.message, action: action, cause: cause, stage: stage)))
        }
        return shown
    }

    private var echoMarkers: [LineMarker] {
        let source = analysis.source
        var shown: [LineMarker] = []
        var index: [Echo: Int] = [:]
        for echo in evaluation.echoes where echo.file == source.file {
            if let at = index[echo] {
                shown[at].count += 1
                continue
            }
            guard let range = source.utf16Range(of: echo.range) else { continue }
            index[echo] = shown.count
            shown.append(LineMarker(location: range.location, kind: .echo, message: echo.text, stage: .evaluation))
        }
        return shown
    }
}
