import AppKit
import Testing
@testable import SCADEditor

/// A render's markers in the editor: shown once per render beside the
/// analysis's, kept through a new analysis, not repeating one the editor
/// already shows, and gone from a line typed on since.
@MainActor
@Suite("Render markers — in the editor")
struct RenderMarkerEditorTests {

    private static let text = "cube(1);\ntranslate(undef) cube(1);\n"
    private static let warning = "Unable to convert translate(undef) parameter to a vec3 or vec2 of numbers"
    private static let feed = RenderMarkerFeed(generation: 1, messages: RenderMessages(lined: [
        .init(severity: .warning, text: warning, line: 2),
    ], unlined: []), text: text)

    private func editor() -> (SourceNSTextView, SourceTextCoordinator) {
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: Self.text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        return (textView, coordinator)
    }

    private func renderMessages(_ coordinator: SourceTextCoordinator) -> [String] {
        coordinator.lineMarkers.markers.filter { $0.stage == .render }.map(\.message)
    }

    @Test func aRendersMarkersShowBesideTheAnalysisAndOutliveIt() {
        let (_, coordinator) = editor()
        coordinator.show(Self.feed)
        #expect(renderMessages(coordinator) == [Self.warning])
        coordinator.show(MarkerFeed(generation: 1, markers: [LineMarker(location: 0, kind: .error, message: "e")]))
        #expect(renderMessages(coordinator) == [Self.warning])
        #expect(coordinator.lineMarkers.messages.map(\.message) == ["e"])
    }

    @Test func oneTheEditorAlreadyShowsOnItsLineIsLeftOut() {
        let (_, coordinator) = editor()
        let location = (Self.text as NSString).range(of: "translate").location
        coordinator.show(MarkerFeed(generation: 1, markers: [LineMarker(location: location, kind: .warning, message: Self.warning)]))
        coordinator.show(Self.feed)
        #expect(renderMessages(coordinator).isEmpty)
    }

    @Test func typingOnItsLineRemovesItAndTheSameRenderDoesntBringItBack() {
        let (textView, coordinator) = editor()
        coordinator.show(Self.feed)
        let cube = (Self.text as NSString).range(of: "cube(1);\n", options: .backwards).location
        textView.insertText("x", replacementRange: NSRange(location: cube, length: 0))
        #expect(renderMessages(coordinator).isEmpty)
        coordinator.show(Self.feed)
        #expect(renderMessages(coordinator).isEmpty)
    }

    @Test func typingOnAnotherLineMovesIt() {
        let (textView, coordinator) = editor()
        coordinator.show(Self.feed)
        textView.insertText("// a\n", replacementRange: NSRange(location: 0, length: 0))
        let marker = coordinator.lineMarkers.markers.first { $0.stage == .render }
        #expect(marker?.location == (textView.string as NSString).range(of: "translate").location)
    }

    @Test func aNewRenderReplacesTheLast() {
        let (_, coordinator) = editor()
        coordinator.show(Self.feed)
        coordinator.show(RenderMarkerFeed(generation: 2, messages: .none, text: Self.text))
        #expect(renderMessages(coordinator).isEmpty)
    }
}
