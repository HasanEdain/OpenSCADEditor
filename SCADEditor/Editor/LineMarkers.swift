import Foundation

/// A document's line markers: kept in step with edits to the text, and
/// grouped by line for showing. Plain logic, apart from any view.
struct LineMarkers {

    private(set) var markers: [LineMarker] = []

    init(_ markers: [LineMarker] = []) {
        self.markers = markers
    }

    /// The analysis's messages: without the folds' badges or a render's
    /// markers, which are kept apart (`RenderMarkers`) and added each time.
    var messages: [LineMarker] { markers.filter { $0.kind != .folded && $0.stage != .render } }

    /// The text changed over `editedRange` (its new extent) by `delta`
    /// characters: a marker after the edit moves with its line; one inside
    /// the edited text moves to the edit's start, until the next analysis
    /// replaces it.
    mutating func textEdited(in editedRange: NSRange, changeInLength delta: Int) {
        let oldEnd = editedRange.location + editedRange.length - delta
        for index in markers.indices {
            let location = markers[index].location
            if location >= oldEnd {
                markers[index].location = location + delta
            } else if location > editedRange.location {
                markers[index].location = editedRange.location
            }
        }
    }

    /// The markers grouped by the line they fall on in `text`, each group most
    /// severe first (then in text order), the groups in text order. A marker
    /// past the end of the text belongs to the last line.
    func groups(in text: NSString) -> [LineMarkerGroup] {
        groups(in: text, lines: 0 ..< Int.max)
    }

    /// The groups of the lines starting in `lines` (UTF-16 offsets) only,
    /// the line holding `lines`' start included: the lines in view, so a
    /// file with thousands of markers groups a few.
    func groups(in text: NSString, lines: Range<Int>) -> [LineMarkerGroup] {
        let first = text.lineRange(for: NSRange(location: min(max(0, lines.lowerBound), text.length), length: 0)).location
        var byLine: [Int: [LineMarker]] = [:]
        for marker in markers {
            let location = min(max(0, marker.location), text.length)
            // A marker past the end belongs to the last line, which starts before it.
            guard location >= first, location < lines.upperBound || location == text.length else { continue }
            let lineStart = text.lineRange(for: NSRange(location: location, length: 0)).location
            guard lineStart < lines.upperBound else { continue }
            byLine[lineStart, default: []].append(marker)
        }
        return byLine.keys.sorted().map { lineStart in
            let sorted = (byLine[lineStart] ?? []).sorted {
                ($0.kind.rank, -$0.location) > ($1.kind.rank, -$1.location)
            }
            return LineMarkerGroup(lineStart: lineStart, markers: sorted)
        }
    }
}
