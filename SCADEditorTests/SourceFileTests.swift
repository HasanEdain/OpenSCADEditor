import Foundation
import Testing
@testable import SCADEditor

/// A file is part of every name's and message's identity, so the same place
/// in two files is two different places.
@Suite("Source files — names and messages know their file")
struct SourceFileTests {

    private let document = SourceFileID(URL(filePath: "/Models/Stove.scad"))
    private let library = SourceFileID(URL(filePath: "/Models/lib/Pieces.scad"))

    @Test func aFileIsItsStandardizedPath() {
        #expect(SourceFileID(URL(filePath: "/Models/lib/../Stove.scad")) == document)
        #expect(document.name == "Stove.scad")
        #expect(SourceFileID.unsaved.name == "untitled")
        #expect(SourceFileID.unsaved != document)
    }

    @Test func theSamePlaceInTwoFilesIsTwoPlaces() throws {
        let text = "x = 1;\necho(x);"
        let inDocument = ScopeResolution(Parser.parse(SourceText(text, file: document)))
        let inLibrary = ScopeResolution(Parser.parse(SourceText(text, file: library)))
        let a = try #require(inDocument.bindings.first)
        let b = try #require(inLibrary.bindings.first)
        #expect(a.nameRange == b.nameRange)
        #expect(a.location != b.location)
        #expect(a.location.file == document)
        #expect(inDocument.uses.first?.resolution == .binding(a.location))
        #expect(inDocument.binding(at: b.location) == nil)
    }

    @Test func everyMessageNamesItsFile() async {
        let parsed = Parser.parse(SourceText("x = ;", file: library))
        #expect(parsed.diagnostics.map(\.file) == [library])
        let warned = Parser.parse(SourceText("x = 1;\nx = 2;\ny = \"\\q\";", file: library))
        #expect(ScopeResolution(warned).warnings(in: warned).map(\.file) == [library])
        #expect(warned.escapeWarnings.map(\.file) == [library])
        let evaluated = await Evaluation.run(Parser.parse(SourceText("assert(false);\nz = 1 + \"a\";", file: library)))
        #expect(evaluated.diagnostics.map(\.file) == [library, library])
    }

    @Test func anUnsavedDocumentIsUnsaved() {
        #expect(SourceText("x = 1;").file == .unsaved)
        #expect(Parser.parse(SourceText("x = ;")).diagnostics.first?.file == .unsaved)
    }
}
