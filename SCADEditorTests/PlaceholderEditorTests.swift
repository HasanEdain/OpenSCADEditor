import AppKit
import Testing
@testable import SCADEditor

/// A completed call's placeholders in the editor: the first chosen, Tab
/// and Shift-Tab between them, typing fills one, leaving the call ends them.
@MainActor
@Suite("Placeholders — in the editor", .serialized, .timeLimit(.minutes(1)))
final class PlaceholderEditorTests {

    private let editor = CompletionHarness()

    @Test func acceptingACallChoosesItsFirstPlaceholder() {
        editor.start("")
        editor.complete("cub", choosing: "cube")
        #expect(editor.textView.string == "cube([x, y, z])")
        #expect(editor.selectedText == "x")
        #expect(editor.coordinator.placeholders?.ranges.count == 3)
        #expect(editor.coordinator.placeholderTokens.tokens.count == 3)        // drawn
    }

    @Test func tabFillsInTurnAndTheCodeIsWhatWasTyped() {
        editor.start("")
        editor.complete("cub", choosing: "cube")
        editor.type("10")
        editor.press(#selector(NSResponder.insertTab(_:)))
        #expect(editor.selectedText == "y")
        editor.type("20")
        editor.press(#selector(NSResponder.insertTab(_:)))
        editor.type("30")
        #expect(editor.textView.string == "cube([10, 20, 30])")
        #expect(editor.coordinator.placeholders == nil)                        // every one filled
        #expect(editor.coordinator.placeholderTokens.tokens.isEmpty)
    }

    @Test func shiftTabGoesBack() {
        editor.start("")
        editor.complete("cyl", choosing: "cylinder")
        editor.press(#selector(NSResponder.insertTab(_:)))
        editor.press(#selector(NSResponder.insertTab(_:)))
        #expect(editor.selectedText == "r2")
        editor.press(#selector(NSResponder.insertBacktab(_:)))
        #expect(editor.selectedText == "r1")
    }

    @Test func aBracketTypedOverAPlaceholderReplacesIt() {
        editor.start("")
        editor.complete("cyl", choosing: "cylinder")
        editor.type("[")
        #expect(editor.textView.string.hasPrefix("cylinder([, r1"))             // not [h]
    }

    @Test func leavingTheCallEndsThemAndTabIsATabAgain() {
        editor.start("x = 1;\n")
        editor.complete("cub", choosing: "cube")
        editor.textView.setSelectedRange(NSRange(location: 0, length: 0))
        #expect(editor.coordinator.placeholders == nil)
        #expect(!editor.coordinator.placeholderCommand(#selector(NSResponder.insertTab(_:))))
        // Tab is then the editor's own: a tab with spaces turned off (`SoftTabTests`).
        editor.coordinator.update(revision: 0, style: .standard, tabInsertsSpaces: false)
        #expect(!editor.coordinator.textView(editor.textView, doCommandBy: #selector(NSResponder.insertTab(_:))))
    }

    @Test func oneUndoTakesBackTheWholeCall() {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        editor.start("")
        grouped.beginUndoGrouping()
        editor.type("cub")
        grouped.endUndoGrouping()
        grouped.beginUndoGrouping()
        editor.textView.complete(nil)
        editor.press(#selector(NSResponder.insertNewline(_:)))
        grouped.endUndoGrouping()
        #expect(editor.textView.string == "cube([x, y, z])")
        grouped.undo()
        #expect(editor.textView.string == "cub")
        #expect(editor.coordinator.placeholders == nil)
    }

    @Test func yourModuleCompletesWithItsParameters() {
        editor.start("module box(w, h, d) {}\n")
        editor.complete("bo", choosing: "box")
        #expect(editor.textView.string.hasSuffix("box(w, h, d)"))
        #expect(editor.selectedText == "w")
    }

    @Test func aNameBeforeAnOpenBracketIsCompletedAlone() {
        editor.start("x = 1;\n")
        editor.type("(1);")
        editor.textView.setSelectedRange(NSRange(location: 7, length: 0))
        editor.complete("cub", choosing: "cube")
        #expect(editor.textView.string == "x = 1;\ncube(1);")
        #expect(editor.coordinator.placeholders == nil)
    }
}
