import Foundation

/// The regions folded: the text each hides (UTF-16) and how many lines.
/// View state: never in the text, the storage or undo, and forgotten with
/// the window. Folds move with edits before them; an edit inside one, or a
/// selection reaching into one, opens it, so nothing changes or is chosen
/// out of sight.
nonisolated struct FoldState: Sendable {

    /// One folded region.
    struct Fold: Equatable, Sendable {
        var hidden: NSRange
        /// Its hidden lines, counted when folded: an edit inside opens it, so
        /// the count holds while it stays folded.
        let lineCount: Int
    }

    private(set) var folds: [Fold] = []

    var isEmpty: Bool { folds.isEmpty }

    func isFolded(_ span: FoldSpan) -> Bool { folds.contains { $0.hidden == span.hidden } }

    /// Whether the line starting at `location` is hidden.
    func hides(lineStartingAt location: Int) -> Bool {
        folds.contains { NSLocationInRange(location, $0.hidden) }
    }

    mutating func fold(_ span: FoldSpan, lineCount: Int) {
        guard !isFolded(span) else { return }
        folds.append(Fold(hidden: span.hidden, lineCount: lineCount))
    }

    mutating func unfold(_ span: FoldSpan) { unfold(hidden: span.hidden) }

    mutating func unfold(hidden: NSRange) {
        folds.removeAll { $0.hidden == hidden }
    }

    mutating func unfoldAll() { folds.removeAll() }

    /// Opens the folds `selection` reaches into; whether any opened.
    mutating func reveal(_ selection: NSRange) -> Bool {
        let before = folds.count
        folds.removeAll { fold in
            selection.length == 0 ? NSLocationInRange(selection.location, fold.hidden)
                                  : NSIntersectionRange(selection, fold.hidden).length > 0
        }
        return folds.count != before
    }

    /// Moves the folds with an edit of `range` (as it is now) that changed
    /// the length by `delta`. A fold the edit comes after stays; one the edit
    /// is wholly before moves, unless the edit reaches the opening line's
    /// newline, which would join a hidden line to it; any fold the edit
    /// touches opens. Whether any opened.
    mutating func textEdited(in range: NSRange, changeInLength delta: Int) -> Bool {
        let oldEnd = NSMaxRange(range) - delta
        let before = folds.count
        folds = folds.compactMap { fold in
            if range.location >= NSMaxRange(fold.hidden) { return fold }
            guard oldEnd < fold.hidden.location else { return nil }
            var moved = fold
            moved.hidden.location += delta
            return moved
        }
        return folds.count != before
    }
}
