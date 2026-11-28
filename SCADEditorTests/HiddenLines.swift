import AppKit
@testable import SCADEditor

/// For `spike-fold-gutter`: hides lines (from 1) by skipping their
/// paragraphs, as folding would.
@MainActor
final class HiddenLines: NSObject, NSTextContentManagerDelegate {

    var lines: Set<Int> = []
    /// Each line's start (UTF-16), so a paragraph's line is a search away.
    private let lineStarts: [Int]
    private(set) var asked = 0

    init(text: NSString) {
        var starts: [Int] = []
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length),
                                 options: [.byLines, .substringNotRequired]) { _, range, _, _ in
            starts.append(range.location)
        }
        lineStarts = starts
    }

    /// The line (from 1) holding `offset`.
    func line(of offset: Int) -> Int {
        var low = 0, high = lineStarts.count
        while low < high {
            let middle = (low + high) / 2
            if lineStarts[middle] <= offset { low = middle + 1 } else { high = middle }
        }
        return low
    }

    nonisolated func textContentManager(_ textContentManager: NSTextContentManager, shouldEnumerate textElement: NSTextElement,
                                        options: NSTextContentManager.EnumerationOptions = []) -> Bool {
        MainActor.assumeIsolated {
            asked += 1
            guard !lines.isEmpty, let start = textElement.elementRange?.location else { return true }
            let offset = textContentManager.offset(from: textContentManager.documentRange.location, to: start)
            return !lines.contains(line(of: offset))
        }
    }
}
