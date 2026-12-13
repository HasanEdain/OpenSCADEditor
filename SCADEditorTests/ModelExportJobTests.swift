import Foundation
import Testing
@testable import SCADEditor

/// One Export STL's render through a stand-in for OpenSCAD
/// (`ModelExportJob`), and placing its file (`ExportedFilePlacement`).
@Suite("Export STL — rendering and placing")
struct ModelExportJobTests {

    private static let stl = Data("solid model".utf8)

    private let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "ModelExportJob-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func request(features: [String] = []) -> ModelExportJob.Request {
        ModelExportJob.Request(text: "cube(1);\n", document: folder.appending(path: "box.scad"),
                               executable: URL(filePath: "/stand-in/OpenSCAD"), searchPath: nil, features: features)
    }

    /// The path after `-o` in a launch: where OpenSCAD is told to write.
    static func output(of launch: RenderJob.Launch) -> URL? {
        guard let flag = launch.arguments.firstIndex(of: "-o"), launch.arguments.indices.contains(flag + 1) else { return nil }
        return URL(filePath: launch.arguments[flag + 1])
    }

    /// A stand-in that writes `data` where it's told, unless `nil`, and exits with `exit`, printing `output`.
    static func openSCAD(writing data: Data? = stl, exit: Int32? = 0, output: String = "") -> RenderJob.Runner {
        { launch in
            if let data, let file = Self.output(of: launch) { try data.write(to: file) }
            return ProcessResult(exitCode: exit, output: output, duration: .milliseconds(30))
        }
    }

    @Test func aRenderIsBinarySTLFromStandardInputWithTheFeaturesEnabled() async throws {
        let launched = LaunchRecorder()
        let result = await ModelExportJob.run(request(features: ["roof"]), scratch: folder) { launch in
            await launched.record(launch)
            return try await Self.openSCAD()(launch)
        }
        let launch = try #require(await launched.launch)
        #expect(launch.arguments.contains("--export-format=binstl"))
        #expect(launch.arguments.contains("--enable=roof"))
        #expect(launch.arguments.last == "-")
        #expect(launch.input == Data("cube(1);\n".utf8))
        #expect(launch.workingFolder.standardizedFileURL == folder.standardizedFileURL)
        guard case .rendered(let file, _, _) = result else {
            Issue.record("expected a rendered file, got \(result)")
            return
        }
        #expect(try Data(contentsOf: file) == Self.stl)
    }

    @Test func exitingZeroWithoutAFileIsAFailure() async {
        // What OpenSCAD does when the sandbox stops its write (`Spikes/RelatedFile.md`).
        let result = await ModelExportJob.run(request(), scratch: folder, run: Self.openSCAD(writing: nil))
        #expect(result == .failed(reason: "OpenSCAD wrote nothing"))
    }

    @Test func anEmptyFileIsAFailure() async {
        let result = await ModelExportJob.run(request(), scratch: folder, run: Self.openSCAD(writing: Data()))
        #expect(result == .failed(reason: "OpenSCAD wrote nothing"))
    }

    @Test func openSCADsErrorIsTheReasonNamingTheModel() async {
        let error = "ERROR: Parser error in file \"<stdin>\", line 1: syntax error"
        let result = await ModelExportJob.run(request(), scratch: folder,
                                              run: Self.openSCAD(writing: nil, exit: 1, output: error))
        #expect(result == .failed(reason: "ERROR: Parser error in file \"box.scad\", line 1: syntax error"))
    }

    @Test func anEmptyModelIsAFailure() async {
        let result = await ModelExportJob.run(request(), scratch: folder,
                                              run: Self.openSCAD(writing: nil, exit: 1, output: RenderJob.emptyModel))
        #expect(result == .failed(reason: "the model is empty"))
    }

    @Test func aFailedRenderLeavesNoFolderBehind() async throws {
        _ = await ModelExportJob.run(request(), scratch: folder, run: Self.openSCAD(writing: nil))
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        #expect(left.isEmpty)
    }

    @Test func aRenderIsPlacedWhereThereIsNoFile() throws {
        let rendered = folder.appending(path: "rendered.stl"), destination = folder.appending(path: "box.stl")
        try Self.stl.write(to: rendered)
        try ExportedFilePlacement.place(rendered, at: destination)
        #expect(try Data(contentsOf: destination) == Self.stl)
    }

    @Test func aRenderReplacesTheFileThere() throws {
        let rendered = folder.appending(path: "rendered.stl"), destination = folder.appending(path: "box.stl")
        try Data("solid old".utf8).write(to: destination)
        try Self.stl.write(to: rendered)
        try ExportedFilePlacement.place(rendered, at: destination)
        #expect(try Data(contentsOf: destination) == Self.stl)
        #expect(!FileManager.default.fileExists(atPath: rendered.path(percentEncoded: false)))
    }
}

