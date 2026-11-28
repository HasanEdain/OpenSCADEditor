import Foundation
import Testing
@testable import SCADEditor

/// A window's document is analysed off the main actor, one analysis at a
/// time, always of its latest text; a result for changed text is dropped.
@MainActor
@Suite("Document analyzer — the latest text, off the main thread")
struct DocumentAnalyzerTests {

    /// Records what was analysed, on which thread, and holds an analysis
    /// until the test lets it finish.
    actor Recorder {
        private(set) var analysed: [String] = []
        private(set) var onMainThread: [Bool] = []
        private var held: [String: CheckedContinuation<Void, Never>] = [:]
        private var holding: Set<String> = []

        func hold(_ text: String) { holding.insert(text) }

        func release(_ text: String) {
            holding.remove(text)
            held.removeValue(forKey: text)?.resume()
        }

        func analysing(_ text: String, onMainThread main: Bool) async {
            analysed.append(text)
            onMainThread.append(main)
            guard holding.contains(text) else { return }
            await withCheckedContinuation { held[text] = $0 }
        }

        func isHolding(_ text: String) -> Bool { held[text] != nil }
    }

    private static let waitStep = Duration.milliseconds(5)
    private static let waitSteps = 2_000

    /// Whether the caller runs on the main thread. `Thread.isMainThread` is
    /// unavailable in async code, so the analysis reads it through this
    /// synchronous call, which runs on the analysis's own thread.
    private nonisolated static func isOnMainThread() -> Bool { Thread.isMainThread }

    private func analyzer(_ recorder: Recorder) -> DocumentAnalyzer {
        DocumentAnalyzer { @concurrent source in
            await recorder.analysing(source.text, onMainThread: Self.isOnMainThread())
            return EditorAnalysis(analysis: DocumentAnalysis(source), evaluation: Evaluation(diagnostics: [], echoes: []), duration: .zero)
        }
    }

    /// Waits, a bounded time, until `condition` holds.
    private func wait(until condition: () async -> Bool) async throws {
        for _ in 0 ..< Self.waitSteps {
            if await condition() { return }
            try await Task.sleep(for: Self.waitStep)
        }
        Issue.record("timed out waiting")
    }

    @Test func editsDuringAnAnalysisCollapseIntoOneOfTheLatestText() async throws {
        let recorder = Recorder()
        await recorder.hold("a")
        let analyzer = analyzer(recorder)
        analyzer.textChanged(SourceText("a"))
        try await wait { await recorder.isHolding("a") }
        analyzer.textChanged(SourceText("b"))
        analyzer.textChanged(SourceText("c"))
        await recorder.release("a")
        try await wait { analyzer.latest?.analysis.source.text == "c" }
        #expect(await recorder.analysed == ["a", "c"])
    }

    @Test func aResultForChangedTextIsNeverShown() async throws {
        let recorder = Recorder()
        await recorder.hold("a")
        await recorder.hold("b")
        let analyzer = analyzer(recorder)
        analyzer.textChanged(SourceText("a"))
        try await wait { await recorder.isHolding("a") }
        analyzer.textChanged(SourceText("b"))
        await recorder.release("a")
        try await wait { await recorder.isHolding("b") }
        // "a" finished, but the text had changed: nothing is shown yet.
        #expect(analyzer.latest == nil)
        await recorder.release("b")
        try await wait { analyzer.latest != nil }
        #expect(analyzer.latest?.analysis.source.text == "b")
    }

    @Test func analysisRunsOffTheMainThread() async throws {
        let recorder = Recorder()
        let analyzer = analyzer(recorder)
        analyzer.textChanged(SourceText("cube(1);"))
        try await wait { analyzer.latest != nil }
        #expect(await recorder.onMainThread == [false])
    }

    @Test func anAnalysisHoldsEveryMessageInEveryFile() async {
        let files = MemoryLoader(files: [
            "/m/doc.scad": "use <lib.scad>\nx = f();\necho(u);",
            "/m/lib.scad": "function f() = assert(false, \"in lib\") 1;",
        ])
        let source = SourceText(files.files["/m/doc.scad"] ?? "", file: SourceFileID(URL(filePath: "/m/doc.scad")))
        let result = await EditorAnalysis.make(source, libraries: LibraryContext(loader: files, cache: UsedFileCache()))
        #expect(result.diagnostics.map { "\($0.file.name):\($0.line): \($0.message)" } == [
            "doc.scad:3: Ignoring unknown variable \"u\"",
            "lib.scad:1: Assertion 'false' failed: \"in lib\"",
        ])
    }
}
