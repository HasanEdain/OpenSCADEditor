import Foundation
import Testing
@testable import SCADEditor

/// The text OpenSCAD renders: the document's own, its paths relative to its
/// folder made absolute, nothing else changed and no line moved.
@Suite("Render — the copy OpenSCAD reads")
struct RenderSourceTests {

    private static let useFixture = Fixture.folder.appending(path: "Language/UseInclude/Use.scad")
    private static let importFixture = Fixture.folder.appending(path: "NativePreview/UnsupportedImport.scad")

    private func folder(of file: URL) -> String {
        file.deletingLastPathComponent().path(percentEncoded: false)
    }

    @Test func aUsedFileBesideTheDocumentIsNamedAbsolutely() throws {
        let text = try String(contentsOf: Self.useFixture, encoding: .utf8)
        let copy = RenderSource.text(text, document: Self.useFixture)
        let absolute = folder(of: Self.useFixture) + "Library/Library.scad"
        #expect(copy.contains("use <\(absolute)>"))
        #expect(copy.replacingOccurrences(of: absolute, with: "Library/Library.scad") == text)    // nothing else
        #expect(copy.split(separator: "\n", omittingEmptySubsequences: false).count
                == text.split(separator: "\n", omittingEmptySubsequences: false).count)
    }

    @Test func anImportsLiteralPathIsMadeAbsolute() throws {
        let text = try String(contentsOf: Self.importFixture, encoding: .utf8)
        let copy = RenderSource.text(text, document: Self.importFixture)
        #expect(copy.contains("import(\"\(folder(of: Self.importFixture))UnsupportedImportShape.stl\")"))
    }

    @Test(arguments: [
        "use <MCAD/boxes.scad>\n",                       // not beside the document: found on the library path
        "use </Library/Fonts/x.scad>\n",                // already absolute
        "import(\"/tmp/part.stl\");\n",                 // already absolute
        "import(name);\n",                              // not a literal
        "translate([1, 0, 0]) cube(\"part.stl\");\n",   // not a file reader
        "",
    ])
    func whatNeedsNoRewritingIsLeftAlone(_ text: String) {
        #expect(RenderSource.text(text, document: Self.useFixture) == text)
    }

    @Test func surfaceNamedFileAndNonASCIIPathsAreRewritten() {
        let copy = RenderSource.text("surface(file = \"höhe map.dat\", center = true);\n", document: Self.useFixture)
        #expect(copy == "surface(file = \"\(folder(of: Self.useFixture))höhe map.dat\", center = true);\n")
    }

    @Test func aPathWithAQuoteIsEscaped() {
        let copy = RenderSource.text(#"import("a\"b.stl");"#, document: Self.useFixture)
        #expect(copy == "import(\"\(folder(of: Self.useFixture))a\\\"b.stl\");")
    }

    @Test func anUnsavedDocumentIsLeftAsItIs() {
        let text = "use <Library/Library.scad>\nimport(\"part.stl\");\n"
        #expect(RenderSource.text(text, document: nil) == text)
    }
}
