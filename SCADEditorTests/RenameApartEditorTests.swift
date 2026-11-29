import AppKit
import Testing
@testable import SCADEditor

/// Renaming apart from OpenSCAD's overwrite warning: the warning's
/// **Rename…**, the popover asking only for the new name and saying what
/// changes, and the rename made as one undo step.
@MainActor
@Suite("Rename apart — from the overwrite warning", .serialized, .timeLimit(.minutes(1)))
final class RenameApartEditorTests {

    private let editor = CompletionHarness()
    private static let text = "x = 1;\nx = x + 1;\necho(x, u);\n"

    private var overwrite: Int { (Self.text as NSString).range(of: "x = x").location }

    @Test func onlyTheOverwriteWarningOffersRename() async throws {
        let analysis = await EditorAnalysis.make(SourceText(Self.text), libraries: nil)
        let markers = analysis.documentMarkers { _ in }
        let offered = markers.filter { $0.action?.title == EditorAnalysis.renameTitle }
        #expect(offered.map(\.location) == [overwrite])
        #expect(offered.first?.message.contains("overwritten") == true)
        #expect(markers.contains { $0.message.contains("\"u\"") && $0.action == nil })     // unknown, no Rename…
        #expect(!analysis.documentMarkers.contains { $0.action != nil })                 // none without the action
    }

    @Test func thePopoverAsksOnlyForTheNewNameAndSaysWhatChanges() throws {
        editor.start(Self.text)
        editor.coordinator.showRenameApart(at: overwrite)
        let model = try #require(editor.coordinator.renameModel)
        #expect(model.isFixed)
        #expect(model.newName == "x_1")
        #expect(model.changesMeaning)
        guard case .success(let plan) = model.outcome else {
            Issue.record("no plan: \(String(describing: model.outcome))")
            return
        }
        #expect(plan.change?.message == "Line 2 will use the value from line 1")
        #expect(editor.selectedText == "x")                                    // the popover opens at the overwrite
        #expect(editor.textView.selectedRange().location == overwrite)
    }

    @Test func renamingApartIsOneUndoStepAndRestoresTheSelection() throws {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        grouped.beginUndoGrouping()
        editor.start(Self.text)
        grouped.endUndoGrouping()
        editor.coordinator.showRenameApart(at: overwrite)
        let selection = editor.textView.selectedRange()
        let model = try #require(editor.coordinator.renameModel)
        grouped.beginUndoGrouping()
        model.rename()
        grouped.endUndoGrouping()
        #expect(editor.textView.string == "x_1 = 1;\nx = x_1 + 1;\necho(x, u);\n")
        #expect(editor.coordinator.document.text == editor.textView.string)
        grouped.undo()
        #expect(editor.textView.string == Self.text)
        #expect(editor.textView.selectedRange() == selection)
    }

    @Test func nothingOpensWhileTheAnalysisLags() {
        editor.start(Self.text)
        editor.textView.insertText(" ", replacementRange: NSRange(location: 0, length: 0))
        editor.coordinator.showRenameApart(at: overwrite + 1)
        #expect(editor.coordinator.renameModel == nil)
    }

    @Test func nothingOpensWhereNoAssignmentIs() {
        editor.start(Self.text)
        editor.coordinator.showRenameApart(at: 0 + 1)                         // inside the first `x = 1`'s line
        #expect(editor.coordinator.renameModel == nil)
    }
}
