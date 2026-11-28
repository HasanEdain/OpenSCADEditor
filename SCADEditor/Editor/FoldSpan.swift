import Foundation

/// A region that can fold, in the text shown (UTF-16): the line it opens
/// on, the lines it hides, and where its closing line ends. It hides the
/// lines from the one after its opening line up to its closing line, and
/// the closing line too when that holds only the closer (and `;` or `,`):
/// then `closing` is that line's text, which the fold's badge shows.
nonisolated struct FoldSpan: Hashable, Sendable {
    /// Where the opening line starts: the gutter row its triangle is on.
    let openingLineStart: Int
    /// The hidden lines, whole: a line is hidden when it starts in here.
    let hidden: NSRange
    /// The end of the closing line: the span runs from its opening line to here.
    let end: Int
    /// The closing line's text when it is hidden too, such as `)` or `];`.
    let closing: String?
    /// How many lines it hides.
    let lineCount: Int

    /// Whether `location` is on the span's lines, opening and closing included.
    func covers(_ location: Int) -> Bool {
        openingLineStart <= location && location < end
    }
}
