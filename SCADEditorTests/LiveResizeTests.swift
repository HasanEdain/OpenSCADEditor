import AppKit
import Testing
@testable import SCADEditor

/// A taller window shows its new rows as it grows: the viewport is laid out
/// when the clip view's frame changes, not when a live resize ends. Only the
/// clip view's frame changes then, the text view's height being its text's.
@MainActor
@Suite("Resizing — a taller window lays out the rows it shows", .serialized, .timeLimit(.minutes(1)))
final class LiveResizeTests {

    private let editor = CompletionHarness()
    private static let lineCount = 400
    private static let tallerHeight: CGFloat = 900

    @Test func theViewportReachesTheNewBottomAtOnce() throws {
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        editor.start((0 ..< Self.lineCount).map { "cube(\($0));\n" }.joined())
        editor.textView.scrollRangeToVisible(NSRange(location: 0, length: 0))
        editor.textView.layoutSubtreeIfNeeded()
        let layout = try #require(editor.textView.textLayoutManager)
        let content = try #require(layout.textContentManager)
        let before = try #require(laidOutEnd(layout, content))

        editor.window.setContentSize(NSSize(width: editor.window.frame.width, height: Self.tallerHeight))
        // No turn of the run loop: what a live resize draws from.
        let after = try #require(laidOutEnd(layout, content))
        let shownBottom = editor.textView.visibleRect.maxY
        let lastShown = try #require(layout.textLayoutFragment(for: CGPoint(x: 0, y: shownBottom - 1)))
        let lastShownStart = content.offset(from: content.documentRange.location, to: lastShown.rangeInElement.location)
        #expect(after > before, "the viewport stayed at \(before)")
        #expect(after >= lastShownStart, "laid out to \(after), the bottom row starts at \(lastShownStart)")
    }

    /// Where the laid-out viewport ends, as a UTF-16 offset.
    private func laidOutEnd(_ layout: NSTextLayoutManager, _ content: NSTextContentManager) -> Int? {
        layout.textViewportLayoutController.viewportRange.map {
            content.offset(from: content.documentRange.location, to: $0.endLocation)
        }
    }
}
