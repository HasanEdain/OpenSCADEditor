import Foundation

/// A region that can fold, in the text shown (UTF-16): the line it opens
/// on, the lines it hides (from the line after that to the start of the
/// closing line, which stays shown), and where its closing line ends.
nonisolated struct FoldSpan: Hashable, Sendable {
    /// Where the opening line starts: the gutter row its triangle is on.
    let openingLineStart: Int
    /// The hidden lines, whole: a line is hidden when it starts in here.
    let hidden: NSRange
    /// The end of the closing line: the span runs from its opening line to here.
    let end: Int

    /// Whether `location` is on the span's lines, opening and closing included.
    func covers(_ location: Int) -> Bool {
        openingLineStart <= location && location < end
    }
}
