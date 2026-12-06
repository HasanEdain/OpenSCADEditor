import Foundation
import Testing
@testable import SCADEditor

/// A render's messages placed as markers: at their line's code, through
/// edits made while it rendered, dropped from a line edited since, and
/// left out where the editor already says the same on that line.
@Suite("Render markers — placed, moved and dropped with edits")
struct RenderMarkersTests {

    private static let text = "a = 1;\n  translate(undef) cube(1);\necho(u);\n"
    private static let messages = RenderMessages(lined: [
        .init(severity: .warning, text: "Unable to convert", line: 2),
        .init(severity: .warning, text: "Ignoring unknown variable \"u\"", line: 3, count: 2),
    ], unlined: [])

    private func place(on current: String = text) -> RenderMarkers {
        RenderMarkers.place(Self.messages, rendered: Self.text, current: current)
    }

    private func offset(of part: String, in text: String = text) -> Int {
        (text as NSString).range(of: part).location
    }

    @Test func eachIsAtItsLinesCodeWithItsCount() {
        let markers = place().markers
        #expect(markers.map(\.location) == [offset(of: "translate"), offset(of: "echo")])
        #expect(markers.map(\.count) == [1, 2])
        #expect(markers.allSatisfy { $0.stage == .render && $0.kind == .warning })
    }

    @Test func aLineOutOfTheRenderedTextIsSkipped() {
        let past = RenderMessages(lined: [.init(severity: .error, text: "x", line: 9)], unlined: [])
        #expect(RenderMarkers.place(past, rendered: Self.text, current: Self.text).markers.isEmpty)
    }

    /// Typed while it rendered: lines before the change stay, after it move, on it go.
    @Test func editsWhileItRenderedMoveOrDropThem() {
        let before = "// note\n" + Self.text
        #expect(place(on: before).markers.map(\.location) == [offset(of: "translate", in: before), offset(of: "echo", in: before)])
        let onLine = Self.text.replacingOccurrences(of: "cube(1)", with: "cube(2)")
        #expect(place(on: onLine).markers.map(\.message) == ["Ignoring unknown variable \"u\""])
        let after = Self.text + "sphere(1);\n"
        #expect(place(on: after).markers.count == 2)
    }

    @Test func anEditOnItsLineDropsItAndOneBeforeItMovesIt() throws {
        var markers = place()
        // Typing on line 2.
        let markersChanged = markers.textEdited(in: NSRange(location: offset(of: "cube"), length: 1), changeInLength: 1)
        #expect(markersChanged)
        #expect(markers.markers.map(\.message) == ["Ignoring unknown variable \"u\""])
        // Typing on line 1 moves line 3's.
        let echo = try #require(markers.markers.first).location
        let movedChanged = markers.textEdited(in: NSRange(location: 0, length: 2), changeInLength: 2)
        #expect(!movedChanged)
        #expect(markers.markers.map(\.location) == [echo + 2])
    }

    @Test func typingAtALinesEndOrJoiningItToTheLastEditsIt() {
        var atEnd = place()
        let lineEnd = offset(of: "cube(1);") + "cube(1);".utf16.count
        let atEndChanged = atEnd.textEdited(in: NSRange(location: lineEnd, length: 1), changeInLength: 1)
        #expect(atEndChanged)
        var joined = place()
        // Deleting the return before line 3 joins it to line 2: both lines change.
        let joinedChanged = joined.textEdited(in: NSRange(location: offset(of: "echo") - 1, length: 0), changeInLength: -1)
        #expect(joinedChanged)
        #expect(joined.markers.isEmpty)
    }

    @Test func oneTheEditorAlreadySaysOnItsLineIsLeftOut() {
        let markers = place()
        let editors = [LineMarker(location: offset(of: "u)"), kind: .warning, message: "Ignoring unknown variable \"u\"")]
        #expect(markers.notRepeating(editors).map(\.message) == ["Unable to convert"])
        let elsewhere = [LineMarker(location: 0, kind: .warning, message: "Ignoring unknown variable \"u\"")]
        #expect(markers.notRepeating(elsewhere).count == 2)
        let otherKind = [LineMarker(location: offset(of: "u)"), kind: .error, message: "Ignoring unknown variable \"u\"")]
        #expect(markers.notRepeating(otherKind).count == 2)
    }
}
