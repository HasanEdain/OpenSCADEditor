import AppKit
import Testing
@testable import SCADEditor

/// The editor's own messages become line markers: the document's own file
/// only, at the exact place, each once, replaced only by a new analysis.
@MainActor
@Suite("Editor diagnostics — the analysis's messages as markers")
struct EditorDiagnosticsTests {

    private func analysis(_ text: String, file: SourceFileID = .unsaved,
                          libraries: LibraryContext? = nil) async -> EditorAnalysis {
        await EditorAnalysis.make(SourceText(text, file: file), libraries: libraries)
    }

    @Test func eachMessageIsAMarkerWhereItStarts() async {
        let text = "é = 1;\necho(u);\nx = ;"
        let markers = await analysis(text).documentMarkers
        let ns = text as NSString
        #expect(markers.map(\.message) == ["syntax error", "Ignoring unknown variable \"u\""]
                || markers.map(\.message) == ["Ignoring unknown variable \"u\"", "syntax error"])
        let unknown = markers.first { $0.message.hasPrefix("Ignoring") }
        #expect(unknown?.location == ns.range(of: "u)").location)   // after a two-byte, one-unit é
        #expect(unknown?.kind == .warning)
        #expect(markers.first { $0.message == "syntax error" }?.kind == .error)
    }

    @Test func messagesInAnotherFileArentShown() async {
        let files = MemoryLoader(files: [
            "/m/doc.scad": "use <lib.scad>\nx = f();\necho(u);",
            "/m/lib.scad": "function f() = assert(false, \"in lib\") 1;",
        ])
        let result = await analysis(files.files["/m/doc.scad"] ?? "", file: SourceFileID(URL(filePath: "/m/doc.scad")),
                                    libraries: LibraryContext(loader: files, cache: UsedFileCache()))
        #expect(result.diagnostics.count == 2)
        #expect(result.documentMarkers.map(\.message) == ["Ignoring unknown variable \"u\""])
    }

    @Test func theSameMessageAtTheSamePlaceIsOneMarker() async {
        let base = await analysis("echo(u);")
        let evaluation = Evaluation(diagnostics: base.analysis.diagnostics, echoes: [])
        let twice = EditorAnalysis(analysis: base.analysis, evaluation: evaluation, duration: .zero)
        #expect(twice.diagnostics.count == 2)
        #expect(twice.documentMarkers.count == 1)
    }

    @Test func aFeedIsShownOncePerAnalysis() {
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: "a;\nb;"))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let first = MarkerFeed(generation: 1, markers: [LineMarker(location: 3, kind: .error, message: "e")])
        coordinator.show(first)
        coordinator.lineMarkers.textEdited(in: NSRange(location: 0, length: 2), changeInLength: 2)
        coordinator.show(first)                                   // the same analysis again: kept as moved
        #expect(coordinator.lineMarkers.markers.map(\.location) == [5])
        coordinator.show(MarkerFeed(generation: 2, markers: []))  // a new one replaces them
        #expect(coordinator.lineMarkers.markers.isEmpty)
    }
}
