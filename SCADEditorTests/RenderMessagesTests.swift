import Foundation
import Testing
@testable import SCADEditor

/// A render's output read into messages: the document's by line, counted;
/// those with no place apart; another file's and `TRACE:` lines left out.
@Suite("Render messages — OpenSCAD's output read")
struct RenderMessagesTests {

    /// OpenSCAD 2026.10.31's own output for a render of `Doc.scad` using a library (captured 2026-12-05).
    private static let output = """
        WARNING: Ignoring unknown variable "u" in file Doc.scad, line 2
        ECHO: undef
        WARNING: Ignoring unknown variable "u" in file Doc.scad, line 2
        ECHO: undef
        WARNING: Ignoring unknown variable "zz" in file /Users/me/lib/l.scad, line 1
        WARNING: Unable to convert translate(undef) parameter to a vec3 or vec2 of numbers in file Doc.scad, line 4
        DEPRECATED: Variable names starting with digits ("1a") will be removed in future releases. in file Doc.scad, line 5
        TRACE: called by 'f' in file Doc.scad, line 7
        WARNING: PolySet -> Manifold conversion failed: NotManifold
        Trying to repair and reconstruct mesh..
        ERROR: [manifold] Input mesh is not closed!
        Total rendering time: 0:00:00.007
        """

    @Test func theDocumentsMessagesAreKeptByLineAndCounted() {
        let messages = RenderMessages.parse(Self.output, document: "Doc.scad")
        #expect(messages.lined == [
            .init(severity: .warning, text: "Ignoring unknown variable \"u\"", line: 2, count: 2),
            .init(severity: .warning, text: "Unable to convert translate(undef) parameter to a vec3 or vec2 of numbers", line: 4),
            .init(severity: .deprecated,
                  text: "Variable names starting with digits (\"1a\") will be removed in future releases.", line: 5),
        ])
    }

    @Test func messagesWithNoPlaceAreKeptApart() {
        let messages = RenderMessages.parse(Self.output, document: "Doc.scad")
        #expect(messages.unlined == [
            .init(severity: .warning, text: "PolySet -> Manifold conversion failed: NotManifold", line: nil),
            .init(severity: .error, text: "[manifold] Input mesh is not closed!", line: nil),
        ])
        #expect(messages.unlinedSummary == "1 error, 1 warning")
    }

    @Test func theSummaryCountsRepeatsAndSaysNothingWhenThereIsNone() {
        let twice = RenderMessages.parse("WARNING: a\nWARNING: a\nWARNING: b\nDEPRECATED: c", document: "Doc.scad")
        #expect(twice.unlinedSummary == "3 warnings, 1 deprecation")
        #expect(RenderMessages.parse("ECHO: 1\n", document: "Doc.scad").unlinedSummary == nil)
        #expect(RenderMessages.parse("", document: "Doc.scad") == .none)
    }

    @Test func anotherFileOfTheSameNameIsntTheDocument() {
        let messages = RenderMessages.parse("WARNING: x in file /lib/Doc.scad, line 3\nWARNING: y in file Doc.scad, line 1",
                                            document: "Doc.scad")
        #expect(messages.lined.map(\.text) == ["y"])
    }

    @Test func aNonASCIIDocumentNameAndMessageAreRead() {
        let messages = RenderMessages.parse("ERROR: Parser error: syntax error in file Kästchen.scad, line 12",
                                            document: "Kästchen.scad")
        #expect(messages.lined == [.init(severity: .error, text: "Parser error: syntax error", line: 12)])
    }
}
