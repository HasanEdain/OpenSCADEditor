import AppKit
import Testing
@testable import SCADEditor

/// Jump to definition in the editor: the definition selected, a fold
/// holding it opened, Go Back, the note, and the ⌘ underline.
@MainActor
@Suite("Jump to definition — in the editor", .serialized, .timeLimit(.minutes(1)))
final class JumpEditorTests {

    private let editor = CompletionHarness()
    private static let text = "module box(w) {\n  cube(w);\n}\nx = 1;\nbox(x);\n"

    private var text: NSString { editor.textView.string as NSString }

    private func location(of marker: String) -> Int { text.range(of: marker).location }

    @Test func jumpingSelectsTheDefinitionAndGoBackReturns() {
        editor.start(Self.text)
        let call = NSRange(location: location(of: "box(x)"), length: 0)
        editor.textView.setSelectedRange(call)
        editor.textView.jumpToDefinition(nil)
        #expect(editor.selectedText == "box")
        #expect(editor.textView.selectedRange().location == location(of: "box(w)"))
        editor.textView.goBack(nil)
        #expect(editor.textView.selectedRange() == call)
    }

    /// A bare block makes no scope: a module defined in one is called outside it, while it is folded away.
    @Test func jumpingIntoAFoldOpensIt() {
        editor.start("{\n  x = 1;\n  module m() {}\n}\nm();\n")
        editor.coordinator.perform(.foldAll)
        let hidden = location(of: "  module m")
        #expect(editor.coordinator.foldState.hides(lineStartingAt: hidden))
        #expect(editor.coordinator.jumpToDefinition(at: location(of: "m();")))
        #expect(editor.selectedText == "m")
        #expect(!editor.coordinator.foldState.hides(lineStartingAt: hidden))
    }

    /// A definition's name is on its fold's opening line, which stays shown: the body stays folded.
    @Test func jumpingToAFoldedDefinitionLeavesItsBodyFolded() {
        editor.start(Self.text)
        editor.coordinator.perform(.foldAll)
        let folds = editor.coordinator.foldState.folds
        try? #require(!folds.isEmpty)
        #expect(editor.coordinator.jumpToDefinition(at: location(of: "box(x)")))
        #expect(editor.selectedText == "box")
        #expect(editor.coordinator.foldState.folds == folds)
    }

    @Test func aBuiltInGetsANoteAndTheCaretStays() {
        editor.start(Self.text)
        let before = NSRange(location: 0, length: 0)
        editor.textView.setSelectedRange(before)
        #expect(editor.coordinator.jumpToDefinition(at: location(of: "cube")))
        #expect(editor.coordinator.definitionNote == "cube: built-in module")
        #expect(editor.textView.selectedRange() == before)
        editor.textView.setSelectedRange(NSRange(location: 1, length: 0))
        #expect(editor.coordinator.definitionNote == nil)                          // moving on closes it
    }

    @Test func awayFromANameNothingHappens() {
        editor.start(Self.text)
        #expect(!editor.coordinator.jumpToDefinition(at: location(of: "\n}")))
        #expect(editor.coordinator.definitionNote == nil)
    }

    @Test func goBackWithNowhereToGoDoesNothing() {
        editor.start(Self.text)
        editor.textView.setSelectedRange(NSRange(location: 3, length: 0))
        editor.textView.goBack(nil)
        #expect(editor.textView.selectedRange() == NSRange(location: 3, length: 0))
    }

    @Test func goBackLandsWhereItLeftEvenAfterTypingAbove() {
        editor.start(Self.text)
        let call = location(of: "box(x)")
        editor.textView.setSelectedRange(NSRange(location: call, length: 0))
        editor.textView.jumpToDefinition(nil)
        editor.textView.insertText("// note\n", replacementRange: NSRange(location: 0, length: 0))
        editor.textView.goBack(nil)
        #expect(editor.textView.selectedRange().location == call + ("// note\n" as NSString).length)
    }

    @Test func holdingCommandUnderlinesTheNameUnderThePointer() {
        editor.start(Self.text)
        editor.coordinator.underlineLink(at: location(of: "box(x)") + 1)
        #expect(editor.coordinator.linkUnderline.rows.count == 1)
        editor.coordinator.underlineLink(at: nil)
        #expect(editor.coordinator.linkUnderline.rows.isEmpty)
        editor.coordinator.underlineLink(at: location(of: "\n}"))                  // no name there
        #expect(editor.coordinator.linkUnderline.rows.isEmpty)
    }

    @Test func theCommandsReachTheEditor() {
        #expect(editor.textView.responds(to: #selector(SourceNSTextView.jumpToDefinition(_:))))
        #expect(editor.textView.responds(to: #selector(SourceNSTextView.goBack(_:))))
    }
}
