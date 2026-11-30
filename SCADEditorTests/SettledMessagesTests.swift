import AppKit
import Testing
@testable import SCADEditor

/// Messages settle per statement: a closed one shows each analysis's at
/// once; the one being typed shows nothing new until it is closed or the
/// caret leaves it, and keeps the last evaluation's markers meanwhile.
@MainActor
@Suite("Settled messages — the statement being typed waits for its end")
struct SettledMessagesTests {

    // MARK: Closed statements

    @Test(arguments: [
        ("x = 1;", true), ("x = 1", false), ("x = 1 +;", true), ("x =", false),
        ("cube(1);", true), ("cube(1)", false), ("cube(", false),
        ("module m() { cube(1); }", true), ("module m() { cube(1);", false), ("module m() cube(1);", true),
        ("module m() cube(1)", false), ("function f() = 1;", true), ("function f() = 1", false),
        ("if (a) x(); else y();", true), ("if (a) x(); else y()", false), ("if (a) { x(); }", true),
        ("for (i = [0 : 1]) cube(i);", true), ("for (i = [0 : 1])", false),
        ("#cube(1);", true), ("#cube(1)", false), ("{ }", true), ("{", false), (";", true),
        ("use <x.scad>", true), ("include <x.scad>", true),
    ])
    func aStatementIsClosedByItsOwnTerminator(_ text: String, _ closed: Bool) throws {
        let statement = try #require(Parser.parse(SourceText(text)).root.nodes.first { $0.isStatement })
        #expect(statement.isClosed == closed, "\(text)")
    }

    // MARK: Settling

    nonisolated private static let before = "x = 1;\necho(x);\n"

    private func analysis(_ text: String) async -> EditorAnalysis {
        await EditorAnalysis.make(SourceText(text), libraries: nil)
    }

    /// `text`'s markers settled with the caret and last edit at `caret` (the
    /// end by default), after `before`'s were shown.
    private func settled(_ text: String, caret: Int? = nil, lastEdit: Int?? = nil,
                         before: String = Self.before) async -> [LineMarker] {
        let shown = await analysis(before).documentMarkers
        let now = await analysis(text)
        let end = (text as NSString).length
        return MarkerSettling.settle(now.documentMarkers, now.settling, caret: caret ?? end,
                                     lastEdit: lastEdit ?? end, shown: shown)
    }

    @Test func theStatementBeingTypedShowsNothingNewAndKeepsTheEvaluation() async {
        let markers = await settled(Self.before + "cub")
        #expect(markers.map(\.message) == ["1"])                 // no syntax error; the echo stays
        #expect(markers.first?.kind == .echo)
    }

    @Test func closingItShowsItsMessagesAtOnce() async {
        let markers = await settled(Self.before + "cub();")
        #expect(Set(markers.map(\.message)) == ["Ignoring unknown module 'cub'", "1"])
    }

    @Test func theCaretLeavingItShowsThemToo() async {
        let markers = await settled(Self.before + "cub", caret: 0)
        #expect(markers.map(\.message) == ["syntax error"])      // evaluation didn't run: no echo
    }

    /// The statement holding the caret but never typed in (a file just
    /// opened, a click into it) isn't being typed.
    @Test func aStatementOnlyHoldingTheCaretShowsItsMessages() async {
        #expect(await settled(Self.before + "cub", lastEdit: .some(nil)).map(\.message) == ["syntax error"])
        #expect(await settled(Self.before + "cub", lastEdit: 0).map(\.message) == ["syntax error"])
    }

    @Test func aFixedErrorOnAClosedLineGoesAtOnce() async {
        let markers = await settled("x = 1;", caret: 5, lastEdit: 5, before: "x = ;")
        #expect(markers.isEmpty)
    }

    @Test func anotherLinesErrorStillShowsAndTheEvaluationDoesntStay() async {
        let markers = await settled("x = ;\necho(2);\ncub", before: "x = 1;\necho(2);\n")
        #expect(markers.map(\.message) == ["syntax error"])
        #expect(markers.first?.location == 4)                     // line 1's, not the one being typed
    }

    /// OpenSCAD reports `cube(`'s error past it (here at the end of the
    /// file), so it is held by where it was caused, not where it shows.
    @Test func aSyntaxErrorReportedPastItsStatementIsTracedToIt() async {
        let text = "cube(\n\n"
        let now = await analysis(text)
        let error = now.documentMarkers.first { $0.message == "syntax error" }
        #expect((error?.location ?? 0) > 5)                       // reported after the line typed
        #expect(MarkerSettling.settle(now.documentMarkers, now.settling, caret: 5, lastEdit: 5, shown: []).isEmpty)
    }

    /// The parser joins the next line into an unclosed call, and its `;`
    /// closes it: by the rule it is closed, so its error shows at once.
    @Test func aCallJoinedToTheNextLinesTerminatorIsClosed() async {
        let now = await analysis("cube(\nx = 1;\n")
        #expect(MarkerSettling.settle(now.documentMarkers, now.settling, caret: 5, lastEdit: 5, shown: [])
                    .map(\.message) == ["syntax error"])
    }

    // MARK: In the editor

    @Test func movingTheCaretSettlesTheSameAnalysisAgain() async {
        let text = Self.before + "cub"
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        let end = (text as NSString).length
        textView.setSelectedRange(NSRange(location: end, length: 0))
        coordinator.lastEdit = end
        let now = await analysis(text)
        coordinator.show(MarkerFeed(generation: 1, markers: now.documentMarkers, settling: now.settling))
        #expect(coordinator.lineMarkers.markers.isEmpty)                         // being typed
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        #expect(coordinator.lineMarkers.markers.map(\.message) == ["syntax error"]) // left: shown
    }
}
