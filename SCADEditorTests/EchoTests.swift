import Foundation
import Testing
@testable import SCADEditor

/// What `echo` prints, as OpenSCAD 2026.10.31 prints it, and in its order:
/// the fixtures' echoes against OpenSCAD's own `.log`; then the editor
/// showing the document's echoes on their lines.
@Suite("Echo — what echo prints, and where the editor shows it")
struct EchoTests {

    /// The fixtures whose echoes are checked; the library is listed so the
    /// files using it run in the corpus too.
    static let fixtures = [
        "Language/Echo/EchoValues.scad",
        "Language/Echo/EchoArguments.scad",
        "Language/Echo/EchoOrder.scad",
        "Language/UseInclude/Library/Library.scad",
        "Language/UseInclude/Use.scad",
        "Language/UseInclude/Include.scad",
    ]
    private static let corpusName = "Echo"

    @Test(.enabled(if: GoldenAnswers.isAvailable, "\(GoldenAnswers.unavailableReason ?? "")"),
          arguments: fixtures.filter { !$0.contains("/Library/") })
    func echoesAsOpenSCADDoes(_ path: String) async throws {
        let corpus = try await GoldenAnswers.shared.corpus(named: Self.corpusName, for: Self.fixtures)
        let logURL = corpus.appending(path: path).deletingPathExtension().appendingPathExtension("log")
        let log = GoldenLog(text: try String(contentsOf: logURL, encoding: .utf8))
        let fixture = try Fixture(path)
        let evaluation = await Evaluation.run(fixture.tree, loader: Fixture.loader)
        #expect(evaluation.echoes.map(\.text) == log.echoes)
    }

    @Test func anEchoIsMarkedAtItsKeyword() async {
        let text = "x = 1;\n  echo(x = x);"
        let echoes = await Evaluation.run(Parser.parse(SourceText(text))).echoes
        #expect(echoes.map(\.text) == ["x = 1"])
        #expect(echoes.first?.line == 2)
        #expect(echoes.first?.range.start.utf8 == (text as NSString).range(of: "echo").location)   // ASCII: UTF-8 is UTF-16
    }

    @Test func echoesBeforeAnErrorAreKept() async {
        let evaluation = await Evaluation.run(Parser.parse(SourceText("echo(1);\nassert(false);\necho(2);")))
        #expect(evaluation.echoes.map(\.text) == ["1"])
        #expect(evaluation.diagnostics.count == 1)
    }

    @Test func aFileWithASyntaxErrorEchoesNothing() async {
        #expect(await Evaluation.run(Parser.parse(SourceText("echo(1);\nx = ;"))).echoes.isEmpty)
    }

    // MARK: In the editor

    @Test func theDocumentsEchoesAreMarkersAfterItsMessages() async {
        let text = "echo(u);\necho(\"hi\");"
        let markers = await EditorAnalysis.make(SourceText(text), libraries: nil).documentMarkers
        #expect(markers.map(\.kind) == [.warning, .echo, .echo])
        #expect(markers.map(\.message) == ["Ignoring unknown variable \"u\"", "undef", "\"hi\""])
        #expect(markers.last?.location == (text as NSString).range(of: "echo(\"").location)
    }

    @Test func theSameEchoAtTheSamePlaceIsOneMarker() async {
        let text = "for (i = [1 : 3]) echo(\"again\");\nfor (i = [1 : 2]) echo(i);"
        let markers = await EditorAnalysis.make(SourceText(text), libraries: nil).documentMarkers
        #expect(markers.map(\.message) == ["\"again\"", "1", "2"])
    }

    @Test func anEchoInALibraryIsntShown() async {
        let files = MemoryLoader(files: [
            "/m/doc.scad": "use <lib.scad>\nm();",
            "/m/lib.scad": "module m() echo(\"in lib\");",
        ])
        let file = SourceFileID(URL(filePath: "/m/doc.scad"))
        let analysis = await EditorAnalysis.make(SourceText(files.files["/m/doc.scad"] ?? "", file: file),
                                                 libraries: LibraryContext(loader: files, cache: UsedFileCache()))
        #expect(analysis.evaluation.echoes.map(\.text) == ["\"in lib\""])
        #expect(analysis.documentMarkers.isEmpty)
    }
}
