import Foundation

/// A stretch of lines that can be folded away: the lines between a
/// bracket that opens on one line and its partner on a later one. The
/// opening and closing lines stay visible.
nonisolated struct FoldRegion: Hashable, Sendable {
    /// The line the region opens on, from 1.
    let openingLine: Int
    /// The lines folding hides, from 1.
    let hiddenLines: ClosedRange<Int>
}
