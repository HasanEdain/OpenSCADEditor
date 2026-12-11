import Foundation

/// Everything the editor reads from one version of a document: its tree,
/// scope resolution (with the files it uses and includes, read through
/// `libraries`), coloring, bracket pairs and fold regions, all from one
/// parse. A value, worked out off the main actor if need be.
nonisolated struct DocumentAnalysis: Sendable {

    let source: SourceText
    let tree: SyntaxTree
    let resolution: ScopeResolution
    let highlights: SyntaxHighlights
    let pairs: BracketPairs
    let folds: [FoldRegion]
    /// The statements spanning lines, which fold (`MultilineStatements`).
    let statements: [SourceRange]

    /// The parser's, scope resolution's and the string escapes' messages.
    var diagnostics: [Diagnostic] { tree.diagnostics + resolution.warnings() + tree.escapeWarnings }

    init(_ text: String) {
        self.init(SourceText(text))
    }

    /// `features` are the experimental features the editor follows.
    init(_ source: SourceText, libraries: LibraryContext? = nil, features: Set<String> = []) {
        self.source = source
        tree = Parser.parse(source)
        resolution = ScopeResolution(tree, loader: libraries?.loader, cache: libraries?.cache, features: features)
        highlights = SyntaxHighlights(tree, resolution: resolution)
        pairs = BracketPairs(tree)
        folds = FoldRegions.regions(in: tree, pairs: pairs)
        statements = MultilineStatements.ranges(in: tree)
    }
}
