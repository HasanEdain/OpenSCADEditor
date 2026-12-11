import Foundation

/// One version of a document, analysed: its tree, resolution and
/// highlights (`DocumentAnalysis`), every message about it, the
/// evaluation's included, and what it echoed. Worked out off the main actor.
nonisolated struct EditorAnalysis: Sendable {

    let analysis: DocumentAnalysis
    let evaluation: Evaluation
    /// How long it took, for the log.
    let duration: Duration
    /// Its open statements and syntax errors' causes, for `MarkerSettling`,
    /// worked out with it rather than on the main actor.
    let settling: MarkerSettling.Context
    /// The variables hiding outer ones that the editor notes, worked out
    /// with it (`ScopeResolution.notedShadows()`).
    let shadows: [Shadow]

    init(analysis: DocumentAnalysis, evaluation: Evaluation, duration: Duration) {
        self.analysis = analysis
        self.evaluation = evaluation
        self.duration = duration
        settling = Self.settling(of: analysis)
        shadows = analysis.resolution.notedShadows()
    }

    /// The parser's, scope resolution's, the string escapes' and
    /// evaluation's messages, in every file they name.
    var diagnostics: [Diagnostic] { analysis.diagnostics + evaluation.diagnostics }

    /// Analyses `source` off the main actor, reading its libraries through
    /// `libraries`, following the experimental `features`.
    @concurrent
    static func make(_ source: SourceText, libraries: LibraryContext?,
                     features: Set<String> = []) async -> EditorAnalysis {
        let clock = ContinuousClock()
        let start = clock.now
        let analysis = DocumentAnalysis(source, libraries: libraries, features: features)
        let evaluation = await Evaluation.run(analysis.tree, resolution: analysis.resolution)
        return EditorAnalysis(analysis: analysis, evaluation: evaluation, duration: clock.now - start)
    }
}
