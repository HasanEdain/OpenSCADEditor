import AppKit
import SwiftUI
import Testing
@testable import SCADEditor

/// Line markers follow their lines through edits, group by line most severe
/// first, and are placed after their line's text, cut at the view's edge.
@MainActor
@Suite("Line markers — on their lines, through edits")
struct LineMarkersTests {

    private func locations(_ markers: LineMarkers) -> [Int] { markers.markers.map(\.location) }

    @Test func aMarkerAfterAnEditMovesWithItsLine() {
        var markers = LineMarkers([LineMarker(location: 10, kind: .error, message: "e")])
        markers.textEdited(in: NSRange(location: 2, length: 3), changeInLength: 3)   // typed 3
        #expect(locations(markers) == [13])
        markers.textEdited(in: NSRange(location: 0, length: 0), changeInLength: -5)  // deleted 5
        #expect(locations(markers) == [8])
    }

    @Test func aMarkerBeforeAnEditStays() {
        var markers = LineMarkers([LineMarker(location: 1, kind: .error, message: "e")])
        markers.textEdited(in: NSRange(location: 4, length: 2), changeInLength: 2)
        #expect(locations(markers) == [1])
    }

    @Test func aMarkerInsideEditedTextMovesToTheEditsStart() {
        var markers = LineMarkers([LineMarker(location: 6, kind: .error, message: "e")])
        markers.textEdited(in: NSRange(location: 4, length: 1), changeInLength: -4)  // replaced 4…9 by one
        #expect(locations(markers) == [4])
    }

    @Test func markersGroupByLineMostSevereFirst() {
        let text = "a = 1;\nb = 2;\nc = 3;" as NSString
        let markers = LineMarkers([
            LineMarker(location: 15, kind: .deprecated, message: "d"),
            LineMarker(location: 8, kind: .warning, message: "w"),
            LineMarker(location: 9, kind: .error, message: "e"),
            LineMarker(location: 0, kind: .warning, message: "first"),
        ])
        let groups = markers.groups(in: text)
        #expect(groups.map(\.lineStart) == [0, 7, 14])
        #expect(groups.map { $0.markers.map(\.message) } == [["first"], ["e", "w"], ["d"]])
        #expect(groups.map(\.hiddenCount) == [0, 1, 0])
    }

    @Test func aMarkerPastTheEndBelongsToTheLastLine() {
        let groups = LineMarkers([LineMarker(location: 99, kind: .error, message: "e")]).groups(in: "a;\nb;" as NSString)
        #expect(groups.map(\.lineStart) == [3])
    }

    @Test func noMarkersNoGroups() {
        #expect(LineMarkers().groups(in: "" as NSString).isEmpty)
    }

    // MARK: Placement

    private static let viewWidth: CGFloat = 900
    private static let viewHeight: CGFloat = 400

    /// A text view showing `text` in a window, laid out, and its coordinator.
    private func editor(_ text: String) throws -> (NSTextView, SourceTextCoordinator, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: Self.viewWidth, height: Self.viewHeight),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: Self.viewWidth, height: Self.viewHeight))
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.frame = scroll.bounds
        textView.autoresizingMask = [.width]
        scroll.documentView = textView
        window.contentView = scroll
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let layout = try #require(textView.textLayoutManager)
        layout.textViewportLayoutController.layoutViewport()
        return (textView, coordinator, window)
    }

    @Test func aMarkerThatDoesntFitGetsARowUnderItsLine() throws {
        let text = String(repeating: "x", count: 90) + ";\nnext();"
        let (textView, coordinator, _) = try editor(text)
        let undo = UndoManager()
        coordinator.undoManager = undo
        let long = String(repeating: "a message too long to fit after the line ", count: 3)
        coordinator.setMarkers([LineMarker(location: 0, kind: .warning, message: long)])
        let badge = try #require(coordinator.markerViews[0]?.frame)
        let lineHeight = ceil(EditorStyle.standard.font.ascender - EditorStyle.standard.font.descender)
        #expect(badge.minY >= textView.textContainerOrigin.y + lineHeight - 1)  // under the first row
        #expect(badge.minX < textView.bounds.width / 2)                          // from the text's start
        let style = textView.textStorage?.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        #expect((style?.paragraphSpacing ?? 0) > 0)
        #expect(textView.string == text)
        #expect(!undo.canUndo)
        // Once it fits, the row goes; the line keeps its tab stops (`TabStops`).
        coordinator.setMarkers([LineMarker(location: 0, kind: .warning, message: "short")])
        let after = textView.textStorage?.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        #expect(after?.paragraphSpacing == 0)
        #expect(after?.defaultTabInterval == style?.defaultTabInterval)
    }

    /// The placed frame holds everything the badge's content needs, in
    /// both directions: half a point short cut "syntax error" to "syntax err…",
    /// and too short a row let badges spill into their neighbours'.
    @Test func aBadgeThatFitsShowsItsWholeContentWithinItsRow() throws {
        let (_, coordinator, _) = try editor("$fn=100;\n\nradius=25;")
        coordinator.setMarkers([
            LineMarker(location: 0, kind: .error, message: "syntax error"),
            LineMarker(location: 10, kind: .warning, message: "Ignoring unknown variable \"u\""),
        ])
        #expect(coordinator.markerViews.count == 2)
        for badge in coordinator.markerViews.values {
            let needs = NSHostingView(rootView: badge.rootView).intrinsicContentSize
            #expect(needs.width <= badge.frame.width)
            #expect(needs.height <= badge.frame.height + 0.5)
        }
    }

    @Test func aLongMarkerOnItsOwnRowWrapsAndItsRowFitsIt() throws {
        let narrow: CGFloat = 300
        let (textView, coordinator, window) = try editor("x = 1;\ny = 2;")
        window.setContentSize(NSSize(width: narrow, height: Self.viewHeight))
        textView.setFrameSize(NSSize(width: narrow, height: Self.viewHeight))
        let long = "\"x\" was assigned on line 1 of \"../lib/parts.scad\" but was overwritten"
        coordinator.setMarkers([LineMarker(location: 0, kind: .deprecated, message: long)])
        let view = try #require(coordinator.markerViews[0])
        let badge = view.frame
        let rowHeight = ceil(EditorStyle.standard.font.ascender - EditorStyle.standard.font.descender)
        #expect(badge.height > rowHeight)                          // wrapped onto more than one line
        let needs = NSHostingView(rootView: view.rootView).intrinsicContentSize
        #expect(needs.height <= badge.height + 0.5)                // and all of it shows
        #expect(badge.maxX <= textView.bounds.maxX)
        let style = textView.textStorage?.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        #expect((style?.paragraphSpacing ?? 0) >= badge.height)
    }

    @Test func badgesOnNeighbouringLinesDontTouch() throws {
        let (_, coordinator, _) = try editor("a;\nb;\nc;")
        coordinator.setMarkers([
            LineMarker(location: 0, kind: .error, message: "one"),
            LineMarker(location: 3, kind: .warning, message: "two"),
        ])
        let first = try #require(coordinator.markerViews[0]?.frame)
        let second = try #require(coordinator.markerViews[3]?.frame)
        #expect(second.minY > first.maxY)
    }

    /// A return at the end of the last line leaves TextKit's empty extra
    /// row, for the caret, in that line's fragment; it isn't the line's row.
    @Test func aBadgeStaysOnTheLastLineAfterItsReturn() throws {
        let (_, coordinator, _) = try editor("a;\necho(1);\n")
        coordinator.setMarkers([
            LineMarker(location: 0, kind: .error, message: "one"),
            LineMarker(location: 3, kind: .echo, message: "1"),
        ])
        let first = try #require(coordinator.markerViews[0]?.frame)
        let last = try #require(coordinator.markerViews[3]?.frame)
        let rowHeight = ceil(EditorStyle.standard.font.ascender - EditorStyle.standard.font.descender)
        #expect(abs(last.minY - first.minY - rowHeight) < 1)                   // the next row, not the one after
    }

    @Test func resizingTheWindowKeepsTheBadges() async throws {
        let (textView, coordinator, _) = try editor("a;\nb;")
        coordinator.setMarkers([LineMarker(location: 0, kind: .error, message: "one")])
        textView.setFrameSize(NSSize(width: Self.viewWidth / 2, height: Self.viewHeight))
        await Task.yield()
        textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
        coordinator.placeMarkers()
        #expect(coordinator.markerViews[0] != nil)
    }

    @Test func aBadgeSitsAfterItsLinesTextAndWithinTheView() throws {
        let text = "cube(1);\nsphere(2);\n" + String(repeating: "long ", count: 200)
        let (textView, coordinator, _) = try editor(text)
        coordinator.setMarkers([
            LineMarker(location: 0, kind: .error, message: "first line"),
            LineMarker(location: 9, kind: .warning, message: "second line"),
            LineMarker(location: 25, kind: .warning, message: "a long line, wrapped"),
        ])
        let badges = coordinator.markerViews
        #expect(badges.keys.sorted() == [0, 9, 20])
        let first = try #require(badges[0]?.frame)
        let second = try #require(badges[9]?.frame)
        let wrapped = try #require(badges[20]?.frame)
        let digit = ("0" as NSString).size(withAttributes: [.font: EditorStyle.standard.font]).width
        #expect(first.minX > textView.textContainerOrigin.x + 8 * digit)        // after "cube(1);"
        #expect(second.minY > first.minY)                                       // on its own line
        for frame in [first, second, wrapped] { #expect(frame.maxX <= textView.bounds.maxX) }
        #expect(wrapped.minY > second.minY)                                     // after the last row
    }
}
