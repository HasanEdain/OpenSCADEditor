import Foundation
import Testing
@testable import SCADEditor

/// A window's Export STL from render to remembered file (`ModelExportModel`),
/// through a stand-in for OpenSCAD.
@Suite("Export STL — an export from start to finish")
struct ModelExportModelTests {

    private let folder: URL
    private let model: URL
    private let destination: URL
    private let store: ExportedFileStore

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "ModelExport-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        model = folder.appending(path: "box.scad")
        destination = folder.appending(path: "box.stl")
        store = ExportedFileStore(defaults: try #require(UserDefaults(suiteName: "ModelExportModelTests.\(UUID().uuidString)")))
    }

    private var request: ModelExportJob.Request {
        ModelExportJob.Request(text: "cube(1);\n", document: model, executable: URL(filePath: "/stand-in/OpenSCAD"),
                               searchPath: nil, features: [])
    }

    private func export(_ run: @escaping RenderJob.Runner) async -> ModelExportModel {
        let exports = ModelExportModel()
        exports.start(request, to: ModelExportModel.Destination(url: destination, isScoped: false), model: model,
                      store: store, run: run)
        await exports.finished()
        return exports
    }

    @Test func anExportWritesTheFileAndRemembersIt() async throws {
        let exports = await export(ModelExportJobTests.openSCAD(writing: Data("solid one".utf8)))
        #expect(exports.outcome == .exported(fileName: "box.stl", duration: .milliseconds(30)))
        #expect(!exports.isRunning)
        #expect(try Data(contentsOf: destination) == Data("solid one".utf8))
        let remembered = try #require(store.file(for: model))
        #expect(remembered.destination()?.standardizedFileURL == destination.standardizedFileURL)
    }

    @Test func aLaterExportReplacesTheFileAndStillFindsIt() async throws {
        _ = await export(ModelExportJobTests.openSCAD(writing: Data("solid one".utf8)))
        _ = await export(ModelExportJobTests.openSCAD(writing: Data("solid two".utf8)))
        #expect(try Data(contentsOf: destination) == Data("solid two".utf8))
        // The replace left the first bookmark stale; the one made again still finds the file.
        #expect(store.file(for: model)?.destination()?.standardizedFileURL == destination.standardizedFileURL)
    }

    @Test func aFailedExportLeavesTheFileThereWhole() async throws {
        try Data("solid old".utf8).write(to: destination)
        let exports = await export(ModelExportJobTests.openSCAD(writing: nil, exit: 1, output: "ERROR: Assertion failed"))
        #expect(exports.outcome == .failed(reason: "ERROR: Assertion failed"))
        #expect(try Data(contentsOf: destination) == Data("solid old".utf8))
        #expect(store.file(for: model) == nil)
    }

    @Test func stoppingEndsTheExportAndWritesNothing() async throws {
        let exports = ModelExportModel()
        exports.start(request, to: ModelExportModel.Destination(url: destination, isScoped: false), model: model,
                      store: store) { _ in
            try? await Task.sleep(for: .seconds(60))
            return ProcessResult(exitCode: nil, output: "", duration: .zero)
        }
        #expect(exports.isRunning)
        exports.stop()
        await exports.finished()
        #expect(exports.outcome == .stopped)
        #expect(!exports.isRunning)
        #expect(!FileManager.default.fileExists(atPath: destination.path(percentEncoded: false)))
    }

    @Test func dismissingClearsTheLine() async {
        let exports = await export(ModelExportJobTests.openSCAD())
        exports.dismiss()
        #expect(exports.outcome == nil)
    }
}
