import AppKit
import Testing
@testable import SCADEditor

/// The symbol menu in the editor: the navigator holds the file's
/// definitions and the one the caret is in; choosing one selects its name.
@MainActor
@Suite("Symbol menu — in the editor", .serialized, .timeLimit(.minutes(1)))
final class SymbolNavigationTests {

    private let editor = CompletionHarness()
    private let navigator = EditorNavigator()

    private static let text = "x = 1;\nmodule a() {\n  module b() {\n    cube(1);\n  }\n}\nfunction g() = 3;\n"

    private func start() async {
        editor.coordinator.attachNavigator(navigator)
        editor.start(Self.text)
        await Task.yield()
    }

    private func symbol(_ name: String) throws -> DocumentSymbol {
        try #require(navigator.symbols.first { $0.name == name })
    }

    @Test func theNavigatorHoldsTheFilesDefinitions() async {
        await start()
        #expect(navigator.symbols.map(\.name) == ["x", "a", "b", "g"])
    }

    @Test func choosingOneSelectsItsName() async throws {
        await start()
        navigator.reveal(try symbol("g"))
        let text = editor.textView.string as NSString
        #expect(editor.textView.selectedRange() == NSRange(location: text.range(of: "g()").location, length: 1))
        #expect(navigator.current?.name == "g")
    }

    @Test func choosingOneInAFoldOpensIt() async throws {
        await start()
        editor.coordinator.perform(.foldAll)
        try #require(!editor.coordinator.foldState.isEmpty)
        navigator.reveal(try symbol("b"))
        #expect(editor.selectedText == "b")
        #expect(!editor.coordinator.foldState.hides(lineStartingAt: (editor.textView.string as NSString).range(of: "  module b").location))
    }

    @Test func theCurrentOneFollowsTheCaret() async {
        await start()
        let text = editor.textView.string as NSString
        editor.textView.setSelectedRange(NSRange(location: text.range(of: "cube").location, length: 0))
        #expect(navigator.current?.name == "b")
        editor.textView.setSelectedRange(NSRange(location: text.range(of: "x = 1").location, length: 0))
        #expect(navigator.current?.name == "x")
    }

    @Test func anEditBeforeADefinitionWaitsForTheNextAnalysis() async throws {
        await start()
        let g = try symbol("g")
        editor.textView.insertText("// moved\n", replacementRange: NSRange(location: 0, length: 0))
        let before = editor.textView.selectedRange()
        navigator.reveal(g)
        #expect(editor.textView.selectedRange() == before)                     // the old offsets would be wrong
    }

    @Test func controlSixListsThemIndentedWithTheirKinds() async {
        await start()
        let menu = editor.coordinator.definitionsMenu()
        #expect(menu.items.map(\.title) == ["x", "a", "b", "g"])
        #expect(menu.items.map(\.indentationLevel) == [0, 0, 1, 0])
        #expect(!menu.items.contains { $0.image == nil || $0.action == nil })
        // ⌃6 reaches the editor; its menu isn't opened here, as it would track the mouse.
        #expect(editor.textView.responds(to: #selector(SourceNSTextView.showDefinitions(_:))))
    }

    /// With the caret scrolled out of view, ⌃6 brings it back and opens
    /// under its line, in view, not past the window's edge.
    @Test func controlSixOpensUnderTheCaretInView() throws {
        editor.window.makeKeyAndOrderFront(nil)
        defer { editor.window.orderOut(nil) }
        editor.start("module a() {}\n" + String(repeating: "cube(1);\n", count: 400))
        editor.textView.setSelectedRange(NSRange(location: 2, length: 0))
        editor.textView.scrollRangeToVisible(NSRange(location: (editor.textView.string as NSString).length, length: 0))
        editor.textView.layoutSubtreeIfNeeded()
        let caretCharacter = NSRange(location: 2, length: 1)
        #expect(editor.textView.segmentRects(for: caretCharacter).allSatisfy { !editor.textView.visibleRect.intersects($0) })
        let point = try #require(editor.coordinator.definitionsMenuPoint())
        let line = try #require(editor.textView.segmentRects(for: caretCharacter).first)
        #expect(editor.textView.visibleRect.contains(point), "\(point) outside \(editor.textView.visibleRect)")
        #expect(abs(point.y - line.maxY) < 1, "\(point) vs line \(line)")
    }

    @Test func anEmptyFileSaysSo() async {
        editor.coordinator.attachNavigator(navigator)
        editor.start("cube(1);\n")
        await Task.yield()
        let menu = editor.coordinator.definitionsMenu()
        #expect(menu.items.map(\.title) == ["No definitions"])
        #expect(menu.items.first?.isEnabled == false)
    }
}
