import AppKit
import Testing
@testable import SCADEditor

/// Tab inserts spaces to the next tab stop when Settings says so, as one
/// undo step, unless it accepts a completion or moves between placeholders;
/// the file's own tabs stay tabs.
@MainActor
@Suite("Tab key — spaces to the next stop", .serialized, .timeLimit(.minutes(1)))
final class SoftTabTests {

    // MARK: Counting

    @Test(arguments: [(0, 4, 4), (2, 4, 2), (3, 4, 1), (4, 4, 4), (5, 3, 1), (0, 1, 1), (7, 10, 3)])
    func spacesReachTheNextStop(_ column: Int, _ width: Int, _ count: Int) {
        #expect(TabStops.spaces(at: column, width: width) == String(repeating: " ", count: count))
    }

    @Test(arguments: [
        ("ab", 2, 4, 2), ("\tab", 3, 4, 6), ("x\n\ty", 4, 4, 5), ("", 0, 4, 0), ("é\t", 2, 4, 4),
    ])
    func aPlacesColumnCountsItsLinesTabsToTheirStops(_ text: String, _ location: Int, _ width: Int, _ column: Int) {
        #expect(TabStops.column(at: location, in: text as NSString, width: width) == column)
    }

    // MARK: In the editor

    private let editor = CompletionHarness()

    private func pressTab(width: Int = TabStops.defaultWidth, spaces: Bool = true) {
        editor.coordinator.update(revision: 0, style: .standard, tabWidth: width, tabInsertsSpaces: spaces)
        editor.press(#selector(NSResponder.insertTab(_:)))
    }

    @Test func tabInsertsSpacesToTheNextStopAsOneUndoStep() {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        grouped.beginUndoGrouping()
        editor.start("ab")
        grouped.endUndoGrouping()
        grouped.beginUndoGrouping()
        pressTab()
        grouped.endUndoGrouping()
        #expect(editor.textView.string == "ab  ")
        #expect(editor.textView.selectedRange() == NSRange(location: 4, length: 0))
        grouped.undo()
        #expect(editor.textView.string == "ab")
    }

    @Test func turnedOffTabInsertsATab() {
        editor.start("ab")
        pressTab(spaces: false)
        #expect(editor.textView.string == "ab\t")
    }

    /// The line's own tab counts to its stop, and stays a tab.
    @Test func theFilesTabsStayTabs() {
        editor.start("\tx")
        pressTab()
        #expect(editor.textView.string == "\tx   ")
    }

    @Test func aSelectionIsReplacedFromItsStart() {
        editor.start("abcdef")
        editor.textView.setSelectedRange(NSRange(location: 1, length: 3))
        pressTab(width: 8)
        #expect(editor.textView.string == "a       ef")
    }

    @Test func withTheListOpenTabAcceptsTheCompletion() {
        editor.start("module cup() {}\n")
        editor.type("cu")
        editor.textView.complete(nil)
        pressTab()
        #expect(editor.textView.string.hasSuffix("cup()"))
        #expect(!editor.textView.string.hasSuffix(" "))
    }

    @Test func aReadOnlyEditorInsertsNothing() {
        editor.start("ab")
        editor.textView.isEditable = false
        pressTab()
        #expect(editor.textView.string == "ab")
    }
}
