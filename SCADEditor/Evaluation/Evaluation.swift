import Foundation
import os

/// What evaluating a file found: the error that stopped it, as OpenSCAD
/// stops at its first, and the warnings before it.
nonisolated struct Evaluation: Sendable {

    /// The evaluation thread's stack. Evaluation recurses as deeply as the
    /// file's calls nest, up to `Evaluator.maximumCallDepth`, which needs
    /// far more than a default thread's stack; only the pages used are
    /// touched.
    static let stackSize = 1 << 30

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "evaluation")

    /// The error and warnings, on OpenSCAD's lines.
    let diagnostics: [Diagnostic]

    /// Evaluates `tree`; nothing when it has a syntax error, since OpenSCAD
    /// doesn't run such a file. `preview` is `$preview`.
    static func run(_ tree: SyntaxTree, preview: Bool = true) async -> Evaluation {
        guard tree.diagnostics.isEmpty else { return Evaluation(diagnostics: []) }
        return await withCheckedContinuation { continuation in
            let thread = Thread {
                continuation.resume(returning: evaluate(tree, preview: preview))
            }
            thread.stackSize = stackSize
            thread.start()
        }
    }

    private static func evaluate(_ tree: SyntaxTree, preview: Bool) -> Evaluation {
        let evaluator = Evaluator(tree, resolution: ScopeResolution(tree), preview: preview)
        let error = evaluator.run()
        var diagnostics = evaluator.warnings
        if let error {
            let line = tree.source.position(of: error.range.start)?.line ?? tree.source.lineCount
            diagnostics.append(Diagnostic(message: error.message, file: tree.source.file, range: error.range, line: line))
            // The message quotes the file's code, so only its line is public.
            logger.notice("Evaluation stopped on line \(line, privacy: .public)")
        }
        return Evaluation(diagnostics: diagnostics)
    }
}
