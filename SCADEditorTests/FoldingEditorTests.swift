import AppKit
import SwiftUI
import Testing
@testable import SCADEditor

/// Folding in the editor: commands and the gutter fold and unfold, hidden
/// lines leave the layout, a badge counts them, the caret or an edit opens
/// a fold, and none of it touches the text or undo.
@MainActor
@Suite("Folding — in the editor", .timeLimit(.minutes(1)))
struct FoldingEditorTests {

    private nonisolated static let text = "module m() {\n  cube(1);\n  sphere(2);\n}\nm();\n"

    private func editor(_ text: String = Self.text)
        throws -> (NSTextView, SourceTextCoordinator, EditorGutter, UndoManager, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
                              backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let undo = UndoManager()
        coordinator.undoManager = undo
        try #require(textView.textLayoutManager).textViewportLayoutController.layoutViewport()
        coordinator.show(LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text)), generation: 1)
        let gutter = try #require(coordinator.gutter)
        return (textView, coordinator, gutter, undo, window)
    }

    /// The rows' lines; the text ends with a newline, so the last is the empty line after it.
    private func rows(_ gutter: EditorGutter) -> [Int] { gutter.rowsInView().map(\.location) }

    @Test func foldingAtTheCaretHidesTheBlocksLinesAndUnfoldingShowsThem() throws {
        let (textView, coordinator, gutter, undo, _) = try editor()
        #expect(rows(gutter) == [0, 13, 24, 37, 39, 44])
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        coordinator.perform(.fold)
        #expect(rows(gutter) == [0, 39, 44])                                // lines 2 to 4 hidden, the closer's too
        #expect(textView.string == Self.text)
        #expect(!undo.canUndo)
        coordinator.perform(.unfold)
        #expect(rows(gutter) == [0, 13, 24, 37, 39, 44])
    }

    @Test func aFoldShowsABadgeCountingItsLinesThatUnfolds() throws {
        let (textView, coordinator, gutter, _, _) = try editor()
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        coordinator.perform(.fold)
        let badge = try #require(coordinator.lineMarkers.markers.first { $0.kind == .folded })
        #expect(badge.message == "3 lines  }")
        #expect(badge.location == 0)
        badge.action?.perform()
        #expect(coordinator.foldState.isEmpty)
        #expect(rows(gutter).count == 6)
        #expect(!coordinator.lineMarkers.markers.contains { $0.kind == .folded })
    }

    @Test func clickingTheTriangleRowTogglesTheFold() throws {
        let (_, coordinator, gutter, _, _) = try editor()
        coordinator.toggleFold(atLine: 0)
        #expect(coordinator.foldState.folds.count == 1)
        coordinator.toggleFold(atLine: 0)
        #expect(coordinator.foldState.isEmpty)
        coordinator.toggleFold(atLine: 38)                                   // "m();" doesn't fold
        #expect(coordinator.foldState.isEmpty)
        #expect(rows(gutter).count == 6)
    }

    @Test func foldingMovesACaretOutOfTheHiddenLines() throws {
        let (textView, coordinator, _, _, _) = try editor()
        textView.setSelectedRange(NSRange(location: 16, length: 0))          // inside "cube(1);"
        coordinator.perform(.fold)
        #expect(coordinator.foldState.folds.count == 1)
        #expect(textView.selectedRange() == NSRange(location: 12, length: 0))  // the opening line's end
    }

    @Test func theCaretLandingInAFoldOpensIt() throws {
        let (textView, coordinator, gutter, _, _) = try editor()
        coordinator.toggleFold(atLine: 0)
        textView.setSelectedRange(NSRange(location: 20, length: 0))          // as find or a jump would
        #expect(coordinator.foldState.isEmpty)
        #expect(rows(gutter).count == 6)
    }

    @Test func anEditBeforeAFoldMovesItAndOneInsideOpensIt() throws {
        let (textView, coordinator, _, undo, _) = try editor()
        coordinator.toggleFold(atLine: 0)
        textView.insertText("x", replacementRange: NSRange(location: 6, length: 0))   // on the opening line
        #expect(coordinator.foldState.folds.first?.hidden.location == 14)
        undo.undo()                                                                    // undo puts back the text…
        #expect(textView.string == Self.text)
        textView.insertText("y", replacementRange: NSRange(location: 20, length: 0))  // …an edit inside opens it
        #expect(coordinator.foldState.isEmpty)
    }

    @Test func foldAllAndUnfoldAll() throws {
        let text = "module a() {\n  cube(1);\n}\nmodule b() {\n  /* x\n  y */\n  cube(2);\n}\n"
        let (_, coordinator, gutter, _, _) = try editor(text)
        coordinator.perform(.foldAll)
        #expect(coordinator.foldState.folds.count == 2)                      // the comment's lines are adjacent: no fold
        #expect(rows(gutter).count == 2)                                     // each module's opening line
        coordinator.perform(.unfoldAll)
        #expect(coordinator.foldState.isEmpty)
        #expect(rows(gutter).count == 9)                                     // and the empty last line
    }

    @Test func theMenuReachesTheEditor() throws {
        let (textView, coordinator, _, _, _) = try editor()
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(FoldCommand.fold.perform(to: textView))
        #expect(coordinator.foldState.folds.count == 1)
        #expect(!FoldCommand.fold.perform(to: NSObject()))
    }

    /// With focus elsewhere in the window (the find bar's field), the
    /// command still reaches the window's editor.
    @Test func theMenuReachesTheEditorWhateverHasFocus() throws {
        let (textView, coordinator, _, _, window) = try editor()
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 20))
        window.contentView?.addSubview(field)
        window.makeFirstResponder(field)
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(FoldCommand.foldAll.perform(inWindow: window))
        #expect(!coordinator.foldState.isEmpty)
    }

    @Test func theFoldCommandsKeepDistinctKeys() {
        let keys = FoldCommand.allCases.map { "\($0.modifiers.rawValue)-\($0.key.character)" }
        #expect(Set(keys).count == keys.count)
    }

    @Test func aFoldedTriangleIsDrawnAndAnOpenOneOnlyOnHover() throws {
        let (_, coordinator, gutter, _, _) = try editor()
        /// The gutter as drawn, its pixels' bytes.
        func image() throws -> [UInt8] {
            let bitmap = try #require(gutter.bitmapImageRepForCachingDisplay(in: gutter.bounds))
            gutter.cacheDisplay(in: gutter.bounds, to: bitmap)
            let data = try #require(bitmap.bitmapData)
            return Array(UnsafeBufferPointer(start: data, count: bitmap.bytesPerRow * bitmap.pixelsHigh))
        }
        func differs(_ one: [UInt8], _ other: [UInt8]) -> Int { zip(one, other).filter { $0 != $1 }.count }
        let plain = try image()
        gutter.setHovering(true)
        let hovered = try image()
        gutter.setHovering(false)
        let leftAgain = try image()
        coordinator.toggleFold(atLine: 0)
        let folded = try image()
        #expect(differs(plain, hovered) > 0)                                 // an open fold's triangle, on hover
        #expect(differs(plain, leftAgain) == 0)                              // gone when the pointer leaves
        #expect(differs(plain, folded) > 0)                                  // a folded one's, always
    }
}
