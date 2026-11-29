import AppKit
import Testing
@testable import SCADEditor

/// A shadowed variable's note in the editor: what it says, that it stays
/// apart from OpenSCAD's messages, and its **Rename…**.
@MainActor
@Suite("Shadow notes — in the editor", .serialized, .timeLimit(.minutes(1)))
final class ShadowNoteTests {

    private static let text = "width = 10;\nmodule part(width) { cube(width); }\npart(2);\n"

    private func analysis(_ text: String) async -> EditorAnalysis {
        await EditorAnalysis.make(SourceText(text), libraries: nil)
    }

    @Test func aShadowIsANoteAtItsInnerName() async throws {
        let notes = await analysis(Self.text).shadowMarkers { _ in }
        let note = try #require(notes.first)
        #expect(notes.count == 1)
        #expect(note.kind == .note)
        #expect(note.message == "\"width\" hides the variable on line 1")
        #expect(note.location == (Self.text as NSString).range(of: "width)").location)
        #expect(note.action?.title == EditorAnalysis.renameTitle)
    }

    @Test func notesStayApartFromOpenSCADsMessages() async {
        let result = await analysis(Self.text)
        #expect(!result.documentMarkers.contains { $0.kind == .note })
        #expect(result.diagnostics.isEmpty)
    }

    @Test func aNoteNamesWhatItHides() async throws {
        let inner = await analysis("module a(s) {\n  module b(s) { cube(s); }\n  b(s);\n}\na(1);\n").shadowMarkers { _ in }
        #expect(inner.map(\.message) == ["\"s\" hides the parameter on line 1"])
        let looped = await analysis("i = 0;\nfor (i = [0 : 1]) cube(i);\n").shadowMarkers { _ in }
        #expect(looped.map(\.message) == ["\"i\" hides the variable on line 1"])
    }

    @Test func aNoteNamesAnotherFilesVariableByFile() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <lib.scad>\nmodule m(w) { cube(w); }\nm(1);\n",
            "/m/lib.scad": "\nw = 1;\n",
        ])
        let resolution = files.resolve("/m/a.scad")
        let notes = resolution.notedShadows().map(resolution.note(for:))
        #expect(notes == ["\"w\" hides the variable on line 2 of \"lib.scad\""])
    }

    @Test func noShadowNoNotes() async {
        #expect(await analysis("a = 1;\nmodule m(b) { cube(b); }\nm(a);\n").shadowMarkers { _ in }.isEmpty)
        #expect(await analysis("").shadowMarkers { _ in }.isEmpty)
    }

    @Test func renameOpensOnTheInnerBinding() async throws {
        let editor = CompletionHarness()
        let navigator = EditorNavigator()
        editor.coordinator.attachNavigator(navigator)
        editor.start(Self.text)
        var renamed: Int?
        let note = try #require(await analysis(Self.text).shadowMarkers { renamed = $0 }.first)
        note.action?.perform()
        let location = try #require(renamed)
        navigator.rename(location)
        let chosen = try #require(editor.coordinator.renameModel?.chosen)
        #expect(chosen.kind == .parameter)
        #expect(chosen.name == "width")
    }
}
