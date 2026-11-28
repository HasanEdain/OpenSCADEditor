import Foundation

/// One version of a document, analysed: its tree, resolution and
/// highlights (`DocumentAnalysis`), every message about it, the
/// evaluation's included, and what it echoed. Worked out off the main actor.
nonisolated struct EditorAnalysis: Sendable {

    let analysis: DocumentAnalysis
    let evaluation: Evaluation
    /// How long it took, for the log.
    let duration: Duration

    /// The parser's, scope resolution's, the string escapes' and
    /// evaluation's messages, in every file they name.
    var diagnostics: [Diagnostic] { analysis.diagnostics + evaluation.diagnostics }

    /// Analyses `source` off the main actor, reading its libraries through
    /// `libraries`.
    @concurrent
    static func make(_ source: SourceText, libraries: LibraryContext?) async -> EditorAnalysis {
        let clock = ContinuousClock()
        let start = clock.now
        let analysis = DocumentAnalysis(source, libraries: libraries)
        let evaluation = await Evaluation.run(analysis.tree, resolution: analysis.resolution)
        return EditorAnalysis(analysis: analysis, evaluation: evaluation, duration: clock.now - start)
    }
}
