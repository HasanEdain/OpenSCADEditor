import Foundation
import os

/// What evaluating a file found: the error that stopped it, as OpenSCAD
/// stops at its first, the warnings before it, and what it echoed.
nonisolated struct Evaluation: Sendable {

    /// The evaluation thread's stack. Evaluation recurses as deeply as the
    /// file's calls nest, up to `Evaluator.maximumCallDepth`, which needs
    /// far more than a default thread's stack; only the pages used are
    /// touched.
    static let stackSize = 1 << 30

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "evaluation")

    /// The error and warnings, on OpenSCAD's lines.
    let diagnostics: [Diagnostic]
    /// What each `echo` printed before evaluation ended, in OpenSCAD's order.
    let echoes: [Echo]
    /// The files `import()` couldn't read without a grant, in call order.
    var unreadImports: [UnreadImport] = []

    /// Evaluates `tree`, with the files it uses and includes read through
    /// `loader` (and used files' resolutions reused from `cache`); nothing
    /// when it has a syntax error, since OpenSCAD doesn't run such a file.
    /// `preview` is `$preview`; `features` the experimental features to
    /// follow (`ScopeResolution.features`).
    static func run(_ tree: SyntaxTree, preview: Bool = true, loader: (any SourceLoader)? = nil,
                    cache: UsedFileCache? = nil, features: Set<String> = []) async -> Evaluation {
        await run(tree, preview: preview) {
            ScopeResolution(tree, loader: loader, cache: cache, features: features)
        }
    }

    /// Evaluates `tree` with a resolution already made for it.
    static func run(_ tree: SyntaxTree, resolution: ScopeResolution, preview: Bool = true) async -> Evaluation {
        await run(tree, preview: preview) { resolution }
    }

    /// Resolves (if need be) and evaluates on the evaluation thread.
    private static func run(_ tree: SyntaxTree, preview: Bool,
                            resolution: @escaping @Sendable () -> ScopeResolution) async -> Evaluation {
        guard tree.diagnostics.isEmpty else { return Evaluation(diagnostics: [], echoes: []) }
        return await withCheckedContinuation { continuation in
            let thread = Thread {
                continuation.resume(returning: evaluate(tree, resolution: resolution(), preview: preview))
            }
            thread.stackSize = stackSize
            thread.start()
        }
    }

    private static func evaluate(_ tree: SyntaxTree, resolution: ScopeResolution, preview: Bool) -> Evaluation {
        let evaluator = Evaluator(tree, resolution: resolution, preview: preview)
        let error = evaluator.run()
        var diagnostics = evaluator.warnings
        if let error {
            let file = error.file ?? tree.source.file
            let source = resolution.trees[file]?.source ?? tree.source
            let line = source.position(of: error.range.start)?.line ?? source.lineCount
            diagnostics.append(Diagnostic(message: error.message, file: file, range: error.range, line: line))
            // The message quotes the file's code, so only its line is public.
            logger.notice("Evaluation stopped on line \(line, privacy: .public)")
        }
        return Evaluation(diagnostics: diagnostics, echoes: evaluator.echoes, unreadImports: evaluator.unreadImports)
    }
}
