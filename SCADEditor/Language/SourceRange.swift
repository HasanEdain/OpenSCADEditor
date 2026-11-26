import Foundation

/// A half-open range of source text, `start ..< end`, in UTF-8 offsets.
/// `start` never follows `end`, by construction.
nonisolated struct SourceRange: Hashable, Sendable {
    let start: SourceOffset
    let end: SourceOffset

    /// `nil` if `end` comes before `start`.
    init?(start: SourceOffset, end: SourceOffset) {
        guard start <= end else { return nil }
        self.start = start
        self.end = end
    }

    /// The empty range at `offset`, which can't run backwards.
    init(emptyAt offset: SourceOffset) {
        start = offset
        end = offset
    }

    var isEmpty: Bool { start == end }
    var length: Int { end.utf8 - start.utf8 }
}
