import Foundation

/// The regions folded: the text each hides (UTF-16), how many lines, and
/// its closing line's text when that is hidden too. View state: never in
/// the text, the storage or undo, and forgotten with the window. Folds move
/// with edits before them; an edit inside one, or a selection reaching into
/// one, opens it, so nothing changes or is chosen out of sight.
nonisolated struct FoldState: Sendable {

    /// One folded region.
    struct Fold: Equatable, Sendable {
        var hidden: NSRange
        /// Its hidden lines: an edit inside opens it, so the count holds while
        /// it stays folded.
        let lineCount: Int
        /// The closing line's text, when it is hidden with the rest.
        let closing: String?
    }

    /// By where each starts hiding: two folds never start on one line.
    private(set) var byStart: [Int: Fold] = [:]
    /// What all of them hide, merged and in order, for `hides`: TextKit asks
    /// it of every line laid out.
    private var hiddenRuns: [NSRange] = []

    var folds: [Fold] { byStart.values.sorted { $0.hidden.location < $1.hidden.location } }

    var isEmpty: Bool { byStart.isEmpty }

    func isFolded(_ span: FoldSpan) -> Bool { byStart[span.hidden.location]?.hidden == span.hidden }

    /// Whether the line starting at `location` is hidden: a binary search.
    func hides(lineStartingAt location: Int) -> Bool {
        endOfHidden(holding: location) != nil
    }

    /// The first run ending after `location`: the one holding it, if any holds it.
    private func runIndex(holding location: Int) -> Int {
        var low = 0, high = hiddenRuns.count
        while low < high {
            let middle = (low + high) / 2
            if NSMaxRange(hiddenRuns[middle]) <= location { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// Where the hidden text holding `location` ends (the merged run's end); `nil` when nothing hides it.
    func endOfHidden(holding location: Int) -> Int? {
        let index = runIndex(holding: location)
        return index < hiddenRuns.count && NSLocationInRange(location, hiddenRuns[index]) ? NSMaxRange(hiddenRuns[index]) : nil
    }

    mutating func fold(_ span: FoldSpan) { foldAll([span]) }

    /// Folds every span, merging once.
    mutating func foldAll(_ spans: [FoldSpan]) {
        for span in spans where !isFolded(span) {
            byStart[span.hidden.location] = Fold(hidden: span.hidden, lineCount: span.lineCount, closing: span.closing)
        }
        merge()
    }

    mutating func unfold(_ span: FoldSpan) { unfold(hidden: span.hidden) }

    mutating func unfold(hidden: NSRange) {
        guard byStart[hidden.location]?.hidden == hidden else { return }
        byStart[hidden.location] = nil
        merge()
    }

    mutating func unfoldAll() {
        byStart.removeAll()
        merge()
    }

    /// Opens the folds `selection` reaches into; whether any opened.
    mutating func reveal(_ selection: NSRange) -> Bool {
        let reached = byStart.filter { _, fold in
            selection.length == 0 ? NSLocationInRange(selection.location, fold.hidden)
                                  : NSIntersectionRange(selection, fold.hidden).length > 0
        }
        guard !reached.isEmpty else { return false }
        for key in reached.keys { byStart[key] = nil }
        merge()
        return true
    }

    /// Moves the folds with an edit of `range` (as it is now) that changed
    /// the length by `delta`. A fold the edit comes after stays; one the edit
    /// is wholly before moves, unless the edit reaches the opening line's
    /// newline, which would join a hidden line to it; any fold the edit
    /// touches opens. Whether any opened.
    mutating func textEdited(in range: NSRange, changeInLength delta: Int) -> Bool {
        guard !byStart.isEmpty else { return false }
        let oldEnd = NSMaxRange(range) - delta
        var moved: [Int: Fold] = [:]
        var opened = false
        for fold in byStart.values {
            if range.location >= NSMaxRange(fold.hidden) {
                moved[fold.hidden.location] = fold
            } else if oldEnd < fold.hidden.location {
                var shifted = fold
                shifted.hidden.location += delta
                moved[shifted.hidden.location] = shifted
            } else {
                opened = true
            }
        }
        byStart = moved
        merge()
        return opened
    }

    private mutating func merge() {
        var runs: [NSRange] = []
        for fold in folds {
            if let last = runs.last, fold.hidden.location <= NSMaxRange(last) {
                runs[runs.count - 1] = NSUnionRange(last, fold.hidden)
            } else {
                runs.append(fold.hidden)
            }
        }
        hiddenRuns = runs
    }
}
