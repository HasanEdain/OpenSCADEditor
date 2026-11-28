import Foundation

/// Where each line of the text shown starts (UTF-16), for the gutter's
/// numbers: a line ends at `\n`, as `SourceText` and OpenSCAD count, so a
/// lone `\r` or a line separator, which TextKit lays out as a paragraph of
/// its own, starts no numbered line. Text ending with `\n` has an empty last
/// line after it.
nonisolated struct LineStarts: Sendable, Equatable {

    /// The first is 0.
    private let starts: [Int]
    /// The text's length.
    let length: Int

    init(_ text: String) {
        var starts = [0], offset = 0
        for unit in text.utf16 {
            offset += 1
            if unit == Self.newline { starts.append(offset) }
        }
        self.starts = starts
        length = offset
    }

    private static let newline = UInt16(UInt8(ascii: "\n"))

    var count: Int { starts.count }

    /// The 1-based number of the line starting exactly at `location`; `nil`
    /// when no line starts there.
    func number(ofLineStartingAt location: Int) -> Int? {
        let index = lastIndex(notAfter: location)
        return starts[index] == location ? index + 1 : nil
    }

    /// The 1-based number of the line holding `location`; past the end, the last line's.
    func number(ofLineHolding location: Int) -> Int {
        lastIndex(notAfter: location) + 1
    }

    /// Where the line holding `location` ends, its newline included: the
    /// next line's start, or the text's end.
    func end(ofLineHolding location: Int) -> Int {
        let next = lastIndex(notAfter: location) + 1
        return next < starts.count ? starts[next] : length
    }

    /// A binary search: the last start at or before `location`, the first for one before it.
    private func lastIndex(notAfter location: Int) -> Int {
        var low = 0, high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if starts[middle] <= location { low = middle + 1 } else { high = middle }
        }
        return max(0, low - 1)
    }
}
