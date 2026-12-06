import AppKit
import Testing
@testable import SCADEditor

/// Extract in the editor: the popover's suggested name and what it says,
/// the extract made through the text view as one undo step, and the
/// context menu's Extract… for a selection.
@MainActor
@Suite("Extract — in the editor", .serialized, .timeLimit(.minutes(1)))
final class ExtractEditorTests {

    private let editor = CompletionHarness()
    private static let text = "module knob(r) {\n  translate([0, 0, 1]) cylinder(r = r, h = 2);\n}\nknob(3);\n"
    private static let statement = "translate([0, 0, 1]) cylinder(r = r, h = 2);"

    private var text: NSString { editor.textView.string as NSString }

    private func select(_ part: String) {
        editor.textView.setSelectedRange((editor.textView.string as NSString).range(of: part))
    }

    @Test func thePopoverSuggestsANameAndSaysWhatItMakes() throws {
        editor.start(Self.text)
        select(Self.statement)
        editor.coordinator.showExtract()
        let model = try #require(editor.coordinator.extractModel)
        #expect(model.kind == .statements)
        #expect(model.name == "part")
        #expect(model.status == "Makes the module `part(r)`")
        model.name = "knob"
        #expect(model.isRefused)
        #expect(model.status == ExtractRefusal.alreadyDefined(name: "knob", line: 1).message)
    }

    @Test func aTakenSuggestionMovesOnAndAnExpressionIsAValue() throws {
        editor.start("module part() {}\nx = 2 * 3;\necho(x);\n")
        select("2 * 3")
        editor.coordinator.showExtract()
        #expect(editor.coordinator.extractModel?.kind == .expression)
        #expect(editor.coordinator.extractModel?.name == "value")
        select("echo(x);")
        editor.coordinator.showExtract()
        #expect(editor.coordinator.extractModel?.name == "part_1")
    }

    @Test func aSelectionThatIsntWholeSaysSo() throws {
        editor.start(Self.text)
        select("cylinder(r")
        editor.coordinator.showExtract()
        let model = try #require(editor.coordinator.extractModel)
        #expect(model.kind == nil)
        #expect(model.isRefused)
        #expect(model.status == ExtractRefusal.notWhole.message)
    }

    @Test func extractingIsOneUndoStepAndRestoresTheSelection() throws {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        grouped.beginUndoGrouping()
        editor.start(Self.text)
        grouped.endUndoGrouping()
        select(Self.statement)
        let selection = editor.textView.selectedRange()
        editor.coordinator.showExtract()
        let model = try #require(editor.coordinator.extractModel)
        grouped.beginUndoGrouping()
        model.extract()
        grouped.endUndoGrouping()
        #expect(editor.textView.string == "module part(r) {\n    \(Self.statement)\n}\n\nmodule knob(r) {\n  part(r = r);\n}\nknob(3);\n")
        #expect(editor.coordinator.document.text == editor.textView.string)
        #expect(editor.selectedText == "part(r = r);")
        grouped.undo()
        #expect(editor.textView.string == Self.text)
        #expect(editor.textView.selectedRange() == selection)
        #expect(grouped.redoActionName == SourceTextCoordinator.extractActionName)
    }

    @Test func nothingOpensWhileTheAnalysisLags() {
        editor.start(Self.text)
        editor.textView.insertText(" ", replacementRange: NSRange(location: 0, length: 0))
        select(Self.statement)
        editor.coordinator.showExtract()
        #expect(editor.coordinator.extractModel == nil)
    }

    @Test func theContextMenuOffersExtractForASelection() throws {
        editor.start(Self.text)
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                    windowNumber: editor.window.windowNumber, context: nil, eventNumber: 0,
                                                    clickCount: 1, pressure: 1))
        select(Self.statement)
        let selected = try #require(editor.coordinator.textView(editor.textView, menu: NSMenu(), for: event, at: 20))
        #expect(selected.items.map(\.title).prefix(3) == [RefactorCommands.renameTitle, RefactorCommands.extractTitle,
                                                           RefactorCommands.surroundTitle])
        #expect(selected.items[safe: 3]?.isSeparatorItem == true)
        editor.textView.setSelectedRange(NSRange(location: 20, length: 0))
        let caret = try #require(editor.coordinator.textView(editor.textView, menu: NSMenu(), for: event, at: 20))
        #expect(!caret.items.contains { $0.title == RefactorCommands.extractTitle })
    }

    @Test func theCommandReachesTheEditor() throws {
        editor.start(Self.text)
        select(Self.statement)
        editor.textView.extractSelection(nil)
        #expect(editor.coordinator.extractModel?.kind == .statements)
    }
}
