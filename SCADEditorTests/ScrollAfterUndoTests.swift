import AppKit
import Testing
@testable import SCADEditor

/// Scrolling a long file up to the top, a step at a time as a trackpad does,
/// reaches it in even steps. Colored only once in view, a line was laid out
/// again in view and AppKit scrolled back to hold the viewport's anchor: a
/// 300 pt step moved 76, 140 and 284 pt near the top (`color-ahead`).
@MainActor
@Suite("Scrolling — up a long file, in even steps", .serialized, .timeLimit(.minutes(1)))
final class ScrollAfterUndoTests {

    private let editor = CompletionHarness()

    /// A long file that uses one module throughout.
    private static let text = "module FooBar(w) { cube(w); }\n"
        + (0 ..< lineCount).map { "translate([\($0), 0, 0]) FooBar(\($0)); // a line to scroll past\n" }.joined()
    private static let lineCount = 600
    private static let step: CGFloat = 300
    /// A step that moves less than this, before the top, was pushed back.
    private static let leastMove = step / 2
    private static let settle = Duration.milliseconds(50)
    private static let stepLimit = 200

    @Test func scrollingUpReachesTheTopInEvenSteps() async throws {
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        editor.start(Self.text)
        try await scrollToTheEnd()
        try await expectEvenStepsToTheTop()
    }

    @Test func scrollingUpAfterARenameUndoneReachesTheTopInEvenSteps() async throws {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        grouped.beginUndoGrouping()
        editor.start(Self.text)
        grouped.endUndoGrouping()
        try await scrollToTheEnd()
        editor.coordinator.showRename()
        let model = try #require(editor.coordinator.renameModel)
        model.newName = "Bazz"
        grouped.beginUndoGrouping()
        model.rename()
        grouped.endUndoGrouping()
        try await Task.sleep(for: Self.settle)
        grouped.undo()
        #expect(editor.textView.string == Self.text)
        // Undo shows what it changed, the definition on the first line among it:
        // back to the end, to scroll up through the text the undo laid out again.
        try await scrollToTheEnd()
        try await expectEvenStepsToTheTop()
    }

    /// The caret on the last call, and the view scrolled to it and settled:
    /// laying out the end moves the view a little after the scroll, more
    /// slowly when the machine is busy, and a step taken first measures that.
    private func scrollToTheEnd() async throws {
        let last = (editor.textView.string as NSString).range(of: "FooBar(\(Self.lineCount - 1))")
        editor.textView.setSelectedRange(NSRange(location: last.location, length: 0))
        editor.textView.scrollRangeToVisible(last)
        let clip = try #require(editor.textView.enclosingScrollView?.contentView)
        var previous = CGFloat.nan
        for _ in 0 ..< Self.stepLimit where clip.bounds.minY != previous {
            previous = clip.bounds.minY
            try await Task.sleep(for: Self.settle)
        }
    }

    private func expectEvenStepsToTheTop() async throws {
        let clip = try #require(editor.textView.enclosingScrollView?.contentView)
        try #require(clip.bounds.minY > Self.step * 10)                 // far from the top to start
        var moves: [CGFloat] = []
        for _ in 0 ..< Self.stepLimit where clip.bounds.minY > 0 {
            let from = clip.bounds.minY
            let target = max(0, from - Self.step)
            clip.scroll(to: NSPoint(x: 0, y: target))
            editor.textView.enclosingScrollView?.reflectScrolledClipView(clip)
            try await Task.sleep(for: Self.settle)
            // The last step lands on the top; any other must move a good part of a step.
            if clip.bounds.minY > 0 { moves.append(from - clip.bounds.minY) }
        }
        #expect(clip.bounds.minY == 0)
        let even = moves.allSatisfy { $0 >= Self.leastMove }
        #expect(even, "steps up moved \(moves.map { Int($0) }) pt")
    }
}
