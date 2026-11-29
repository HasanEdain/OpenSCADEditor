import AppKit
import SwiftUI
import Testing
@testable import SCADEditor

extension FindPasteboardSuites {

    /// The editor's find bar: the standard one, above the text, and its
    /// replacements reach the document through the text view, one undo step each.
    @MainActor
    @Suite("Find bar — the standard one, replacing through undo", .serialized, .timeLimit(.minutes(1)))
    final class FindBarTests {

        private static let text = "box(1);\nbox(2);\nbox(3);\n"

        /// The find pasteboard is the whole system's (what ⌘G finds in every
        /// app); what it held before each test is put back after.
        private let findBefore = NSPasteboard(name: .find).string(forType: .string)

        deinit {
            let find = NSPasteboard(name: .find)
            find.clearContents()
            if let findBefore { find.setString(findBefore, forType: .string) }
        }

        /// The editor as `SourceTextView` makes it, in a window, with `search`
        /// on the find pasteboard, which the find bar searches for.
        private func editor(search: String) -> (NSScrollView, NSTextView, SourceTextCoordinator, UndoManager, NSWindow) {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                                  styleMask: [.titled], backing: .buffered, defer: false)
            let (scrollView, textView) = SourceTextView.makeEditor()
            scrollView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
            window.contentView = scrollView
            KeptAlive.keep(window)
            let coordinator = SourceTextCoordinator(document: SCADDocument(text: Self.text))
            coordinator.attach(textView)
            coordinator.update(revision: 0, style: .standard)
            let undo = UndoManager()
            coordinator.undoManager = undo
            let find = NSPasteboard(name: .find)
            find.clearContents()
            find.setString(search, forType: .string)
            return (scrollView, textView, coordinator, undo, window)
        }

        private func perform(_ action: NSTextFinder.Action, in textView: NSTextView) {
            let item = NSMenuItem()
            item.tag = action.rawValue
            textView.performTextFinderAction(item)
        }

        /// Our own finder, not the text view's (`Spikes/FindInFolds.md`).
        @Test func theEditorUsesItsOwnFindBarAboveTheText() throws {
            let (scrollView, textView, _, _, _) = editor(search: "box")
            let editor = try #require(textView as? SourceNSTextView)
            #expect(!textView.usesFindBar)
            #expect(editor.finder.isIncrementalSearchingEnabled)
            #expect(editor.finder.client === editor.findClient)
            #expect(editor.finder.findBarContainer === scrollView)
            #expect(scrollView.findBarPosition == .aboveContent)
            perform(.showFindInterface, in: textView)
            #expect(scrollView.isFindBarVisible)
            #expect(scrollView.findBarView != nil)
        }

        /// The Find menu reaches the text view's find bar, as ⌘F does.
        @Test func theFindMenuShowsTheBar() {
            let (scrollView, textView, _, _, _) = editor(search: "box")
            #expect(FindCommand.find.perform(to: textView))
            #expect(scrollView.isFindBarVisible)
        }

        /// Every command has its own key, and they are the Mac's usual ones.
        @Test func theFindCommandsKeepTheMacsKeys() {
            let keys = FindCommand.allCases.map { "\($0.modifiers.rawValue)-\($0.key.character)" }
            #expect(Set(keys).count == keys.count)
            #expect(FindCommand.find.key == "f" && FindCommand.find.modifiers == .command)
            #expect(FindCommand.findAndReplace.modifiers == [.command, .option])
            #expect(FindCommand.findPrevious.modifiers == [.command, .shift])
            #expect(FindCommand.useSelectionForFind.key == "e")
        }

        @Test func aCommandWithNothingToSearchSaysSo() {
            #expect(!FindCommand.findNext.perform(to: NSObject()))
        }

        @Test func aReadOnlyViewStillFinds() throws {
            let (_, textView) = SourceTextView.makeEditor(isEditable: false)
            #expect(textView.finder.client === textView.findClient)
            #expect(!textView.isEditable)
        }

        @Test func selectAllSelectsEveryMatch() {
            let (_, textView, _, _, _) = editor(search: "box")
            perform(.showFindInterface, in: textView)
            perform(.selectAll, in: textView)
            #expect(textView.selectedRanges.map(\.rangeValue) == [NSRange(location: 0, length: 3),
                                                                 NSRange(location: 8, length: 3),
                                                                 NSRange(location: 16, length: 3)])
        }

        @Test func useSelectionForFindPutsItOnTheFindPasteboard() {
            let (_, textView, _, _, _) = editor(search: "")
            textView.setSelectedRange(NSRange(location: 4, length: 1))
            perform(.setSearchString, in: textView)
            #expect(NSPasteboard(name: .find).string(forType: .string) == "1")
        }

        /// The bar's replace field can't be set from code, so this replaces
        /// with what it starts with: nothing. What it proves is the path: every
        /// match changes, the document follows, and one undo brings all back.
        @Test func replaceAllIsOneUndoStepThatReachesTheDocument() {
            let (_, textView, coordinator, undo, _) = editor(search: "box")
            perform(.showFindInterface, in: textView)
            perform(.replaceAll, in: textView)
            #expect(textView.string == "(1);\n(2);\n(3);\n")
            #expect(coordinator.document.text == textView.string)
            #expect(undo.canUndo)
            undo.undo()
            #expect(textView.string == Self.text)
            #expect(coordinator.document.text == Self.text)
            #expect(!undo.canUndo)
        }

        @Test func aSearchWithNoMatchChangesNothing() {
            let (_, textView, coordinator, _, _) = editor(search: "sphere")
            perform(.showFindInterface, in: textView)
            perform(.replaceAll, in: textView)
            #expect(textView.string == Self.text)
            #expect(coordinator.document.text == Self.text)
        }
    }
}
