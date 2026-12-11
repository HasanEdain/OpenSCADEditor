import Foundation
import Testing
@testable import SCADEditor

/// A batch run through a stand-in for OpenSCAD (`BatchExportRun`,
/// `BatchExportJob`): the cap on renders at once, each file's outcome, Stop,
/// and what reaches the output folder.
@Suite("Export Variants — running a batch")
struct BatchExportRunTests {

    /// How many stand-in renders run at once, and the most there were.
    private actor Gauge {
        private(set) var running = 0
        private(set) var most = 0
        func enter() {
            running += 1
            most = max(most, running)
        }
        func leave() { running -= 1 }
    }

    private static let rendered = Data("solid".utf8)
    private static let renderTime = Duration.milliseconds(20)
    private static let neverEnds = Duration.seconds(60)

    private let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "BatchExportRun-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func batch(_ names: [String]) throws -> (files: [BatchFile], batch: BatchExportRun.Batch) {
        let members = names.map { "\"\($0)\": {}" }.joined(separator: ", ")
        let setFile = try ParameterSetFile(data: Data("{\"parameterSets\": {\(members)}}".utf8))
        let files = try BatchExportChoices(setFile: setFile).files()
        return (files, BatchExportRun.Batch(text: "cube(1);\n", document: nil, setFile: setFile, folder: folder,
                                           executable: URL(filePath: "/stand-in/OpenSCAD"), searchPath: nil, features: []))
    }

    /// The path after `-o` in a launch: where OpenSCAD is told to write.
    private static func output(of launch: RenderJob.Launch) -> URL? {
        guard let flag = launch.arguments.firstIndex(of: "-o"), launch.arguments.indices.contains(flag + 1) else { return nil }
        return URL(filePath: launch.arguments[flag + 1])
    }

    /// A stand-in that takes `time`, then writes its file and exits 0;
    /// stopped, it reports no exit code, as `ProcessRunner` does.
    private static func writer(_ gauge: Gauge, time: Duration = renderTime) -> RenderJob.Runner {
        { launch in
            await gauge.enter()
            do {
                try await Task.sleep(for: time)
            } catch {
                await gauge.leave()
                return ProcessResult(exitCode: nil, output: "", duration: time)
            }
            await gauge.leave()
            if let output = output(of: launch) { try rendered.write(to: output) }
            return ProcessResult(exitCode: 0, output: "", duration: time)
        }
    }

    private func written() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)).sorted()
    }

    @Test func everyFileIsWrittenNoMoreAtOnceThanTheCap() async throws {
        let (files, batch) = try batch(["a", "b", "c", "d", "e"])
        let gauge = Gauge(), run = BatchExportRun()
        run.start(files, of: batch, jobs: 2, run: Self.writer(gauge))
        #expect(run.isRunning)
        await run.finished()
        #expect(!run.isRunning)
        #expect(run.states == Array(repeating: .finished(.written), count: 5))
        #expect(await gauge.most == 2)
        #expect(try written() == ["a.stl", "b.stl", "c.stl", "d.stl", "e.stl"])
    }

    @Test func aFileAlreadyThereIsReplaced() async throws {
        let (files, batch) = try batch(["a"])
        try Data("old".utf8).write(to: folder.appending(path: "a.stl"))
        let run = BatchExportRun()
        run.start(files, of: batch, run: Self.writer(Gauge()))
        await run.finished()
        #expect(try Data(contentsOf: folder.appending(path: "a.stl")) == Self.rendered)
    }

    @Test func stopEndsTheRendersRunningAndLeavesTheRestUnwritten() async throws {
        let (files, batch) = try batch(["a", "b", "c"])
        let run = BatchExportRun()
        run.start(files, of: batch, jobs: 1, run: Self.writer(Gauge(), time: Self.neverEnds))
        #expect(run.states.first == .rendering)
        run.stop()
        await run.finished()
        #expect(run.states == Array(repeating: .finished(.stopped), count: 3))
        #expect(try written().isEmpty)
    }

    /// What a stand-in's result says, and the outcome it should give.
    struct Ending: CustomTestStringConvertible, Sendable {
        let label: String
        let exitCode: Int32?
        let output: String
        let writes: Bool
        let reason: String
        var testDescription: String { label }
    }

    static let endings: [Ending] = [
        Ending(label: "an error on a line", exitCode: 1, output: "ERROR: Assertion 'false' failed in file <stdin>, line 2\n",
               writes: false, reason: "ERROR: Assertion 'false' failed in file Untitled.scad, line 2"),
        Ending(label: "an empty model", exitCode: 1, output: "Current top level object is empty.\n", writes: false,
               reason: "the model is empty"),
        Ending(label: "nothing written", exitCode: 0, output: "", writes: false, reason: "OpenSCAD wrote nothing"),
        Ending(label: "the set file unread", exitCode: 0,
               output: "ERROR: Cannot open Parameter Set 'sets.json' for reading\n", writes: true,
               reason: "ERROR: Cannot open Parameter Set 'sets.json' for reading"),
        Ending(label: "too long", exitCode: nil, output: "", writes: false, reason: "it took longer than"),
    ]

    @Test(arguments: endings)
    func aFailureIsReportedWithOpenSCADsWords(_ ending: Ending) async throws {
        let (files, batch) = try batch(["a", "b"])
        let run = BatchExportRun()
        run.start(files, of: batch, run: { launch in
            let failing = launch.arguments.contains("a")
            if ending.writes || !failing, let output = Self.output(of: launch) { try Self.rendered.write(to: output) }
            return ProcessResult(exitCode: failing ? ending.exitCode : 0, output: failing ? ending.output : "",
                                 duration: Self.renderTime)
        })
        await run.finished()
        guard case .finished(.failed(let reason)) = run.states.first else {
            Issue.record("not failed: \(run.states)")
            return
        }
        #expect(reason.hasPrefix(ending.reason), "\(reason)")
        // The other set renders all the same.
        #expect(run.states.last == .finished(.written))
        #expect(try written() == ["b.stl"])
    }

    @Test func openSCADThatWontStartFailsEveryFile() async throws {
        struct WontStart: Error {}
        let (files, batch) = try batch(["a", "b"])
        let run = BatchExportRun()
        run.start(files, of: batch, run: { _ in throw WontStart() })
        await run.finished()
        #expect(run.states == Array(repeating: .finished(.failed(reason: "OpenSCAD didn't start")), count: 2))
    }
}
