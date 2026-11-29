import Foundation

/// The lines coloring reaches: those in view, and as many again above and
/// below. Coloring a line lays it out again, and when that line is in view
/// TextKit lays the viewport out from its old anchor and AppKit scrolls to
/// hold it, so a scroll up stalls near the top; colored a screen ahead, a
/// line is colored before it comes into view (`ENGINEERING_LOCAL.md`).
nonisolated enum ColoringReach {

    /// How many screens of lines above and below the view are colored.
    static let screensAhead = 1

    /// Whole lines of `text` (UTF-16): those holding `visible`, and
    /// `screensAhead` times as many above and below, within the text.
    static func lines(around visible: Range<Int>, in text: NSString) -> NSRange {
        let length = text.length
        let start = min(max(visible.lowerBound, 0), length)
        let end = min(max(visible.upperBound, start), length)
        let shown = text.lineRange(for: NSRange(location: start, length: end - start))
        let ahead = lineCount(of: shown, in: text) * screensAhead
        var lower = shown.location
        for _ in 0 ..< ahead where lower > 0 {
            lower = text.lineRange(for: NSRange(location: lower - 1, length: 0)).location
        }
        var upper = NSMaxRange(shown)
        for _ in 0 ..< ahead where upper < length {
            upper = NSMaxRange(text.lineRange(for: NSRange(location: upper, length: 0)))
        }
        return NSRange(location: lower, length: upper - lower)
    }

    /// How many lines `lines` (whole lines) holds; an empty range is one, the empty last line.
    private static func lineCount(of lines: NSRange, in text: NSString) -> Int {
        var count = 0
        var location = lines.location
        repeat {
            location = NSMaxRange(text.lineRange(for: NSRange(location: location, length: 0)))
            count += 1
        } while location < NSMaxRange(lines)
        return count
    }
}
