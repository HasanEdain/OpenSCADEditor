import Foundation

/// A document's line markers: kept in step with edits to the text, and
/// grouped by line for showing. Plain logic, apart from any view.
struct LineMarkers {

    private(set) var markers: [LineMarker] = []

    init(_ markers: [LineMarker] = []) {
        self.markers = markers
    }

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
        var byLine: [Int: [LineMarker]] = [:]
        for marker in markers {
            let location = min(max(0, marker.location), text.length)
            let lineStart = text.lineRange(for: NSRange(location: location, length: 0)).location
            byLine[lineStart, default: []].append(marker)
        }
        return byLine.keys.sorted().map { lineStart in
            let sorted = (byLine[lineStart] ?? []).sorted {
                ($0.severity.rank, -$0.location) > ($1.severity.rank, -$1.location)
            }
            return LineMarkerGroup(lineStart: lineStart, markers: sorted)
        }
    }
}
