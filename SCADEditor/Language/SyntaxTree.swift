import Foundation

/// A parsed file: its source and the lossless tree over it. The tree's
/// tokens, end to end, are the source, so `reprinted` equals the source text.
nonisolated struct SyntaxTree: Sendable {

    let source: SourceText
    let root: SyntaxNode

    /// The source rebuilt from the tree's tokens.
    var reprinted: String {
        root.tokens.map { source.string(in: $0.range) }.joined()
    }

    /// Whether the tree covers the whole source exactly.
    var isLossless: Bool {
        root.range.start.utf8 == 0 && root.range.end == source.end && reprinted == source.text
    }

    /// A tree of the whole file with no structure: every token is a child of
    /// the root. Until the parser builds structure, and for a file with no
    /// tokens, this is the tree.
    static func flat(_ source: SourceText) -> SyntaxTree {
        let children = Lexer.tokens(in: source).map(SyntaxElement.token)
        let root = SyntaxNode(kind: .sourceFile, children: children)
            ?? SyntaxNode(missing: .sourceFile, at: SourceOffset(utf8: 0))
        return SyntaxTree(source: source, root: root)
    }
}
