import Foundation

/// The placeholders of a call just completed (`CompletionInsertion`), as
/// the text now is (UTF-16): which are still unfilled, and the call they
/// are in. View state, never in the text or undo. An edit moves those after
/// it; one that touches a placeholder fills it, and it is gone.
nonisolated struct Placeholders: Equatable, Sendable {

    private(set) var ranges: [NSRange]
    /// The call, from its name to its `)`: leaving it ends them.
    private(set) var call: NSRange

    /// `nil` without any placeholder.
    init?(_ insertion: CompletionInsertion, at location: Int) {
        guard !insertion.placeholders.isEmpty else { return nil }
        ranges = insertion.placeholders.map { NSRange(location: $0.location + location, length: $0.length) }
        call = NSRange(location: location, length: (insertion.text as NSString).length)
    }

    /// Whether `location` is in the call, its ends included.
    func holds(_ location: Int) -> Bool {
        call.location <= location && location <= NSMaxRange(call)
    }

    /// The placeholder `selection` is exactly, if it is one.
    func isPlaceholder(_ selection: NSRange) -> Bool {
        ranges.contains(selection)
    }

    /// The next placeholder after `selection`, or the first; `nil` when none is left.
    func next(after selection: NSRange) -> NSRange? {
        ranges.first { $0.location >= NSMaxRange(selection) && $0 != selection } ?? ranges.first { $0 != selection }
    }

    /// The previous placeholder before `selection`, or the last.
    func previous(before selection: NSRange) -> NSRange? {
        ranges.last { NSMaxRange($0) <= selection.location && $0 != selection } ?? ranges.last { $0 != selection }
    }

    /// Moves them with an edit of `range` (as it is now) that changed the
    /// length by `delta`: those after it move, one it touches is filled.
    mutating func textEdited(in range: NSRange, changeInLength delta: Int) {
        let oldEnd = NSMaxRange(range) - delta
        ranges = ranges.compactMap { placeholder in
            if NSMaxRange(placeholder) < range.location { return placeholder }
            if placeholder.location > oldEnd { return NSRange(location: placeholder.location + delta, length: placeholder.length) }
            return nil
        }
        if oldEnd <= call.location {
            call.location += delta                                  // at or before its start
        } else if range.location <= NSMaxRange(call) {
            call.length = max(0, call.length + delta)               // inside it, or at its end
        }
    }

    var isEmpty: Bool { ranges.isEmpty }
}
