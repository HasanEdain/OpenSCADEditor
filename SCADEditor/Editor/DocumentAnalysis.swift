import Foundation

/// Everything the editor reads from one version of a document: its tree,
/// scope resolution, coloring, bracket pairs and fold regions, all from one
/// parse. A value, worked out off the main actor if need be.
nonisolated struct DocumentAnalysis: Sendable {

    let source: SourceText
    let tree: SyntaxTree
    let resolution: ScopeResolution
    let highlights: SyntaxHighlights
    let pairs: BracketPairs
    let folds: [FoldRegion]

    init(_ text: String) {
        source = SourceText(text)
        tree = Parser.parse(source)
        resolution = ScopeResolution(tree)
        highlights = SyntaxHighlights(tree, resolution: resolution)
        pairs = BracketPairs(tree)
        folds = FoldRegions.regions(in: tree, pairs: pairs)
    }
}
