import AppKit
import SwiftUI
import Testing
@testable import SCADEditor

/// Rename in the editor: the popover's choice at the caret, the rename made
/// through the text view as one undo step, and nothing while the analysis lags.
@MainActor
@Suite("Rename — in the editor", .serialized, .timeLimit(.minutes(1)))
final class RenameEditorTests {

    private let editor = CompletionHarness()
    private static let text = "module FooBar(w) { cube(w); }\nFooBar(w = 2);\nFooBar(3);\n"

    private var text: NSString { editor.textView.string as NSString }

    @Test func thePopoverStartsWithTheDefinitionAtTheCaret() {
        editor.start(Self.text)
        editor.textView.setSelectedRange(NSRange(location: text.range(of: "FooBar(3)").location + 2, length: 0))
        editor.coordinator.showRename()
        #expect(editor.coordinator.renameModel?.chosen?.name == "FooBar")
        #expect(editor.coordinator.renameModel?.newName == "FooBar")
    }

    @Test func renamingIsOneUndoStepAndKeepsTheSelectionOnTheName() throws {
        let grouped = UndoManager()
        grouped.groupsByEvent = false
        editor.coordinator.undoManager = grouped
        grouped.beginUndoGrouping()
        editor.start(Self.text)
        grouped.endUndoGrouping()
        let call = NSRange(location: text.range(of: "FooBar(3)").location, length: 6)
        editor.textView.setSelectedRange(call)
        editor.coordinator.showRename()
        let model = try #require(editor.coordinator.renameModel)
        model.newName = "Bazz"
        grouped.beginUndoGrouping()
        model.rename()
        grouped.endUndoGrouping()
        #expect(editor.textView.string == "module Bazz(w) { cube(w); }\nBazz(w = 2);\nBazz(3);\n")
        #expect(editor.coordinator.document.text == editor.textView.string)
        #expect(editor.selectedText == "Bazz")
        #expect(editor.textView.selectedRange().location == text.range(of: "Bazz(3)").location)
        grouped.undo()
        #expect(editor.textView.string == Self.text)
        #expect(editor.textView.selectedRange() == call)                         // where it was before
        #expect(grouped.redoActionName == SourceTextCoordinator.renameActionName)
    }

    @Test func aRefusedRenameChangesNothing() throws {
        editor.start(Self.text)
        editor.textView.setSelectedRange(NSRange(location: 8, length: 0))
        editor.coordinator.showRename()
        let model = try #require(editor.coordinator.renameModel)
        model.newName = "cube"
        model.rename()
        #expect(editor.textView.string == Self.text)
    }

    @Test func nothingOpensWhileTheAnalysisLags() {
        editor.start(Self.text)
        editor.textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))   // not analysed since
        editor.coordinator.showRename()
        #expect(editor.coordinator.renameModel == nil)
    }

    @Test func thePlanIsntAppliedToAChangedText() throws {
        editor.start(Self.text)
        let source = SourceText(Self.text)
        let resolution = ScopeResolution(Parser.parse(source))
        let definition = try #require(resolution.bindings.first { $0.name == "FooBar" })
        let plan = try RenamePlan.make(renaming: definition.location, to: "Bazz", in: resolution, source: source).get()
        editor.textView.insertText("// edited\n", replacementRange: NSRange(location: 0, length: 0))
        #expect(!editor.coordinator.apply(plan, from: source))
        #expect(editor.textView.string == "// edited\n" + Self.text)
    }

    @Test func theContextMenuOffersRenameForTheNameClicked() throws {
        editor.start(Self.text)
        editor.textView.setSelectedRange(NSRange(location: 0, length: 0))     // the caret is elsewhere
        let name = editor.textView.segmentRects(for: NSRange(location: text.range(of: "FooBar(3)").location + 2, length: 1))
        let point = try #require(name.first).origin
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown,
                                                    location: editor.textView.convert(NSPoint(x: point.x + 1, y: point.y + 2), to: nil),
                                                    modifierFlags: [], timestamp: 0, windowNumber: editor.window.windowNumber,
                                                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        let menu = try #require(editor.textView.menu(for: event))
        let rename = try #require(menu.items.first)
        #expect(rename.title == RefactorCommands.renameTitle)
        #expect(menu.items[safe: 1]?.isSeparatorItem == true)
        editor.textView.renameSymbol(rename)
        #expect(editor.coordinator.renameModel?.chosen?.name == "FooBar")
    }

    @Test func aReadOnlyEditorOffersNoRename() throws {
        editor.start(Self.text)
        editor.textView.isEditable = false
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                    windowNumber: editor.window.windowNumber, context: nil, eventNumber: 0,
                                                    clickCount: 1, pressure: 1))
        #expect(editor.textView.menu(for: event)?.items.contains { $0.title == RefactorCommands.renameTitle } != true)
    }

    @Test func typingStartsInTheNewNameWhenANameIsChosen() async throws {
        editor.start(Self.text)
        editor.textView.setSelectedRange(NSRange(location: text.range(of: "FooBar(3)").location + 2, length: 0))
        editor.window.makeKeyAndOrderFront(nil)                         // a popover shows only from a window on screen
        defer { editor.window.orderOut(nil) }
        editor.coordinator.showRename()
        let popover = try await renamePopoverWindow()
        // The fields top to bottom: Rename, then to.
        let fields = textFields(in: popover.contentView).filter(\.isEditable).sorted {
            $0.convert($0.bounds, to: nil).maxY > $1.convert($1.bounds, to: nil).maxY
        }
        try #require(fields.count == 2)
        let editing = (popover.firstResponder as? NSTextView)?.delegate as? NSTextField
        #expect(editing === fields[1])
        popover.close()
    }

    /// The rename popover's window, once it has shown and placed its focus.
    private func renamePopoverWindow() async throws -> NSWindow {
        for _ in 0..<Self.popoverWaits {
            if editor.coordinator.renameModel?.hasShown == true,
               let window = NSApp.windows.first(where: { $0.contentViewController is NSHostingController<RenameView> }) {
                try await Task.sleep(for: Self.settle)                  // for the view to place its focus
                return window
            }
            try await Task.sleep(for: Self.settle)
        }
        Issue.record("the rename popover never showed")
        throw CancellationError()
    }

    private func textFields(in view: NSView?) -> [NSTextField] {
        guard let view else { return [] }
        return (view as? NSTextField).map { [$0] } ?? view.subviews.flatMap { textFields(in: $0) }
    }

    private static let popoverWaits = 50
    private static let settle = Duration.milliseconds(100)

    @Test func theCommandReachesTheEditor() {
        #expect(editor.textView.responds(to: #selector(SourceNSTextView.renameSymbol(_:))))
    }
}
