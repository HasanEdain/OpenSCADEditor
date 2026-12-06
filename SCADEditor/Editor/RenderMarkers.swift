import Foundation

/// A render's messages as line markers (`error-markers`), each at the start
/// of its line's code, the line's extent kept beside it (UTF-16). They are
/// placed on the text now from the text rendered, which may have changed
/// while it rendered (`TextEdit`): a line before the change keeps its place,
/// one after it moves, one the change touched loses its markers. Each later
/// edit does the same, so a line edited since the render loses its markers.
/// They last until the next render. Plain logic, apart from any view.
nonisolated struct RenderMarkers {

    /// A marker and the line it is about.
    struct Placed {
        var marker: LineMarker
        var line: NSRange
    }

    private(set) var placed: [Placed] = []

    var markers: [LineMarker] { placed.map(\.marker) }

    /// `messages`, numbered by the lines of `rendered`, placed on `current`.
    static func place(_ messages: RenderMessages, rendered: String, current: String) -> RenderMarkers {
        let before = SourceText(rendered), after = SourceText(current)
        let change = TextEdit(from: before.bytes, to: after.bytes)
        var markers = RenderMarkers()
        for message in messages.lined {
            guard let number = message.line, let old = before.lineRange(number),
                  let line = moved(old, by: change), let range = after.utf16Range(of: line) else { continue }
            let location = after.utf16Offset(of: codeStart(of: line, in: after)) ?? range.location
            let marker = LineMarker(location: location, kind: LineMarker.Kind(message.severity), message: message.text,
                                    stage: .render, count: message.count)
            markers.placed.append(Placed(marker: marker, line: range))
        }
        return markers
    }

    /// `line` of the old text where it is in the new, or `nil` if the change touched it.
    private static func moved(_ line: SourceRange, by change: TextEdit) -> SourceRange? {
        guard change.changes else { return line }
        if line.end.utf8 < change.start { return line }
        guard line.start.utf8 > change.oldEnd else { return nil }
        return SourceRange(start: SourceOffset(utf8: line.start.utf8 + change.delta),
                           end: SourceOffset(utf8: line.end.utf8 + change.delta))
    }

    /// The first byte of `line` that isn't a space or tab; its end if there is none.
    private static func codeStart(of line: SourceRange, in source: SourceText) -> SourceOffset {
        var index = line.start.utf8
        while index < line.end.utf8, source.bytes[index] == Byte.space || source.bytes[index] == Byte.tab { index += 1 }
        return SourceOffset(utf8: index)
    }

    /// The text changed over `editedRange` (its new extent) by `delta`: a
    /// marker whose line the edit touched, its ends included, goes; one after
    /// it moves with its line. `true` if one went.
    @discardableResult
    mutating func textEdited(in editedRange: NSRange, changeInLength delta: Int) -> Bool {
        let start = editedRange.location, oldEnd = NSMaxRange(editedRange) - delta
        let count = placed.count
        placed = placed.compactMap { item in
            if start <= NSMaxRange(item.line), oldEnd >= item.line.location { return nil }
            guard item.line.location >= oldEnd else { return item }
            var moved = item
            moved.line.location += delta
            moved.marker.location += delta
            return moved
        }
        return placed.count != count
    }

    /// The markers not already said on their line by one of `shown` with the
    /// same kind and words: the editor's own points at its column.
    func notRepeating(_ shown: [LineMarker]) -> [LineMarker] {
        placed.filter { item in
            !shown.contains { other in
                other.kind == item.marker.kind && other.message == item.marker.message
                    && item.line.location <= other.location && other.location <= NSMaxRange(item.line)
            }
        }.map(\.marker)
    }
}
