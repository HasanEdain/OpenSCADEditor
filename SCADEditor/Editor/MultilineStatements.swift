import Foundation

/// The statements spanning lines, from the tree, for folding (`fold-statements`):
/// a function's expression, an assignment, a module definition or call,
/// `if`, `for` and the rest, wherever they are. Blocks fold by their braces,
/// and `use`, `include` and `;` alone never span lines worth folding.
nonisolated enum MultilineStatements {

    private static let excluded: Set<SyntaxKind> = [.block, .emptyStatement, .useStatement, .includeStatement]

    /// Each statement's range, where its first and last characters are on
    /// different lines, in source order.
    static func ranges(in tree: SyntaxTree) -> [SourceRange] {
        let source = tree.source
        var ranges: [SourceRange] = []
        tree.root.walk { node in
            guard node.isStatement, !excluded.contains(node.kind), !node.isMissing,
                  node.range.end.utf8 > node.range.start.utf8 else { return }
            let last = SourceOffset(utf8: node.range.end.utf8 - 1)
            guard source.lineIndex(of: last) > source.lineIndex(of: node.range.start) else { return }
            ranges.append(node.range)
        }
        return ranges.sorted { $0.start < $1.start }
    }
}
