import Foundation

/// The file's fold regions, from its bracket pairs: every `{ }`, `( )` or
/// `[ ]` with at least one line between its brackets. One region per
/// opening line, the outermost; in the order the pairs are found.
nonisolated enum FoldRegions {

    static func regions(in tree: SyntaxTree, pairs: BracketPairs) -> [FoldRegion] {
        var seen: Set<Int> = []
        return pairs.pairs.compactMap { pair in
            guard let opening = tree.source.position(of: pair.open.start)?.line,
                  let closing = tree.source.position(of: pair.close.start)?.line,
                  closing - opening >= 2, seen.insert(opening).inserted else { return nil }
            return FoldRegion(openingLine: opening, hiddenLines: (opening + 1) ... (closing - 1))
        }
    }
}
