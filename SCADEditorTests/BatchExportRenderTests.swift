import Foundation
import MeshViewKit
import Testing
@testable import SCADEditor

/// Export Variants… rendering real sets through the pinned OpenSCAD, the
/// model read from standard input as Render reads it: each set to its own
/// file in each format, a failed set reported while the rest render, and a
/// set file OpenSCAD can't read failing rather than rendering the defaults.
@Suite("Export Variants — rendering")
struct BatchExportRenderTests {

    private static let fixture = Fixture.folder.appending(path: "Language/Customizer/CustomizerDropdown.scad")
    /// The fixture's model: `cube(size * 5)`.
    private static let sizeScale = 5.0
    private static let zipSignature = Data("PK".utf8)
    private static let executable = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")

    private let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "BatchExportRender-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func setFile(_ sets: [(String, String)]) throws -> ParameterSetFile {
        let members = sets.map { "\"\($0.0)\": \($0.1)" }.joined(separator: ", ")
        return try ParameterSetFile(data: Data("{\"parameterSets\": {\(members)}}".utf8))
    }

    private func batch(_ text: String, document: URL?, _ setFile: ParameterSetFile) -> BatchExportRun.Batch {
        BatchExportRun.Batch(text: text, document: document, setFile: setFile, folder: folder,
                             executable: Self.executable, searchPath: nil, features: [])
    }

    private func written() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)).sorted()
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func eachSetRendersToItsOwnFileInEachFormat() async throws {
        let sets = try setFile([("small", "{\"size\": \"1\"}"), ("-big/er", "{\"size\": 3}")])
        var choices = BatchExportChoices(setFile: sets)
        choices.formats = [.stl, .threeMF]
        let run = BatchExportRun()
        // Unsaved edits are rendered: the text, not the saved file.
        let text = try String(contentsOf: Self.fixture, encoding: .utf8)
        run.start(try choices.files(), of: batch(text, document: Self.fixture, sets))
        await run.finished()
        #expect(run.states == Array(repeating: .finished(.written), count: 4), "\(run.states)")
        for (stem, size) in [("small", 1.0), ("-big-er", 3.0)] {
            let stl = try Data(contentsOf: folder.appending(path: "\(stem).stl"))
            #expect(try STLReaderV1.mesh(from: stl).boundingBox.max.x == size * Self.sizeScale, "\(stem).stl")
            let threeMF = try Data(contentsOf: folder.appending(path: "\(stem).3mf"))
            #expect(threeMF.prefix(Self.zipSignature.count) == Self.zipSignature, "\(stem).3mf")
        }
        #expect(try written() == ["-big-er.3mf", "-big-er.stl", "small.3mf", "small.stl"])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFailedSetIsReportedAndTheRestRender() async throws {
        let sets = try setFile([("big", "{\"size\": 4}"), ("small", "{\"size\": 1}")])
        let text = "size = 2;\nassert(size < 3, \"too big\");\ncube(size);\n"
        let run = BatchExportRun()
        run.start(try BatchExportChoices(setFile: sets).files(), of: batch(text, document: nil, sets))
        await run.finished()
        guard case .finished(.failed(let reason)) = run.states.first else {
            Issue.record("big didn't fail: \(run.states)")
            return
        }
        #expect(reason.hasPrefix("ERROR: Assertion '(size < 3)' failed"), "\(reason)")
        #expect(reason.contains(RenderJob.untitled), "\(reason)")
        #expect(run.states.last == .finished(.written))
        #expect(try written() == ["small.stl"])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aSetFileOpenSCADCantReadFailsRatherThanRenderingTheDefaults() async throws {
        let sets = try setFile([("a", "{\"size\": 1}")])
        let file = try #require(try BatchExportChoices(setFile: sets).files().first)
        let request = BatchExportJob.Request(file: file, text: "size = 2;\ncube(size);\n", document: nil,
                                             setFile: folder.appending(path: "missing.json"), folder: folder,
                                             executable: Self.executable, searchPath: nil, features: [])
        let outcome = await BatchExportJob.run(request, scratch: FileManager.default.temporaryDirectory)
        guard case .failed(let reason) = outcome else {
            Issue.record("not failed: \(outcome)")
            return
        }
        #expect(reason.contains(BatchExportJob.unreadSetFile), "\(reason)")
        #expect(try written().isEmpty)
    }
}
