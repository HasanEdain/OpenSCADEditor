import AppKit
import Testing
@testable import SCADEditor

/// Surround With… in the editor: the popover says what it wraps and offers
/// the modules, the wrap is one undo step with the call's placeholders
/// ready, and the menus reach it.
@MainActor
@Suite("Surround With — in the editor", .serialized, .timeLimit(.minutes(1)))
final class SurroundEditorTests {

    private let editor = CompletionHarness()
    private static let text = "difference() {\n  cube(10);\n  sphere(6);\n}\n"

    private func caret(before part: String) {
        let location = (editor.textView.string as NSString).range(of: part).location
        editor.textView.setSelectedRange(NSRange(location: location, length: 0))
    }

    @Test func thePopoverSaysWhatItWrapsAndOffersModulesTakingChildren() throws {
        editor.start(Self.text)
        caret(before: "sphere")
        editor.coordinator.showSurround(at: nil)
        let model = try #require(editor.coordinator.surroundModel)
        #expect(model.status == "Wraps `sphere(6);`")
        #expect(model.session?.items.contains { $0.name == "translate" } == true)
        model.filter = "tr"
        #expect(model.session?.items.map(\.name) == ["translate"])
        model.filter = "zz"
        #expect(!model.canSurround)
    }

    @Test func aRefusalIsSaid() throws {
        editor.start("difference() {\n  if (a) cube(10);\n  sphere(6);\n}\n")
        caret(before: "if (a)")
        editor.coordinator.showSurround(at: nil)
        let model = try #require(editor.coordinator.surroundModel)
        #expect(model.status == SurroundRefusal.grouping(.firstOfDifference).message)
        #expect(!model.canSurround)
    }

    @Test func surroundingIsOneUndoStepWithThePlaceholdersReady() throws {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        grouped.beginUndoGrouping()
        editor.start(Self.text)
        grouped.endUndoGrouping()
        caret(before: "sphere")
        editor.coordinator.showSurround(at: nil)
        let model = try #require(editor.coordinator.surroundModel)
        model.filter = "translate"
        grouped.beginUndoGrouping()
        model.accept()
        grouped.endUndoGrouping()
        let wrapped = "difference() {\n  cube(10);\n  translate([x, y, z]) {\n      sphere(6);\n  }\n}\n"
        #expect(editor.textView.string == wrapped)
        #expect(editor.coordinator.document.text == wrapped)
        #expect(editor.selectedText == "x")
        editor.press(#selector(NSResponder.insertTab(_:)))
        #expect(editor.selectedText == "y")
        grouped.undo()
        #expect(editor.textView.string == Self.text)
        #expect(grouped.redoActionName == SurroundPlan.actionName)
    }

    @Test func aCallWithNoArgumentsLeavesTheCaretAfterTheBrace() throws {
        editor.start("translate([1, 0, 0]) {\n  cube(10);\n  sphere(6);\n}\n")
        editor.textView.setSelectedRange((editor.textView.string as NSString).range(of: "cube(10);\n  sphere(6);"))
        editor.coordinator.showSurround(at: nil)
        let model = try #require(editor.coordinator.surroundModel)
        model.filter = "union"
        model.accept()
        let wrapped = "translate([1, 0, 0]) {\n  union() {\n      cube(10);\n      sphere(6);\n  }\n}\n"
        #expect(editor.textView.string == wrapped)
        let afterBrace = NSMaxRange((wrapped as NSString).range(of: "union() {"))
        #expect(editor.textView.selectedRange() == NSRange(location: afterBrace, length: 0))
    }

    @Test func nothingOpensWhileTheAnalysisLags() {
        editor.start(Self.text)
        editor.textView.insertText(" ", replacementRange: NSRange(location: 0, length: 0))
        editor.coordinator.showSurround(at: nil)
        #expect(editor.coordinator.surroundModel == nil)
    }

    @Test func theContextMenuOffersItFromThePlaceClicked() throws {
        editor.start(Self.text)
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                    windowNumber: editor.window.windowNumber, context: nil, eventNumber: 0,
                                                    clickCount: 1, pressure: 1))
        let clicked = (editor.textView.string as NSString).range(of: "sphere").location
        let menu = try #require(editor.coordinator.textView(editor.textView, menu: NSMenu(), for: event, at: clicked))
        let item = try #require(menu.items.first { $0.title == RefactorCommands.surroundTitle })
        editor.textView.surroundWith(item)
        #expect(editor.coordinator.surroundModel?.status == "Wraps `sphere(6);`")
    }

    @Test func theCommandReachesTheEditor() {
        editor.start(Self.text)
        caret(before: "cube")
        editor.textView.surroundWith(nil)
        #expect(editor.coordinator.surroundModel?.status == "Wraps `cube(10);`")
    }
}
