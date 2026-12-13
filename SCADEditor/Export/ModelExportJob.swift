import Foundation
import os

/// One Export STL's render: the saved model's text given on OpenSCAD's
/// standard input from the model's folder, as Render gives it
/// (`RenderJob`), with its libraries and experimental features alike,
/// written as binary STL into a fresh folder in the app's container. The
/// app places the file itself (`ExportedFilePlacement`): OpenSCAD, the
/// app's child, can't write beside the model, and exits 0 when it couldn't
/// (`Spikes/RelatedFile.md`), so a run counts only once its file is there.
nonisolated enum ModelExportJob {

    /// What one export renders.
    struct Request: Sendable {
        /// The model's text, as just saved.
        let text: String
        /// The saved model, whose folder relative paths start from.
        let document: URL
        let executable: URL
        let searchPath: LibrarySearchPath?
        let features: [String]
    }

    /// How a render ended.
    enum Result: Equatable, Sendable {
        /// The STL at `file`, inside `folder`, which the caller discards once it is placed.
        case rendered(file: URL, folder: URL, duration: Duration)
        /// OpenSCAD's own reason where it gave one.
        case failed(reason: String)
        case stopped
    }

    static let fileName = "model.stl"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "export")

    /// Renders `request` into a fresh folder inside `scratch`. `@concurrent`,
    /// so the render runs off the caller's actor.
    @concurrent
    static func run(_ request: Request, scratch: URL = FileManager.default.temporaryDirectory,
                    run: RenderJob.Runner = RenderJob.processRunner) async -> Result {
        let folder = scratch.appending(path: "Export-\(UUID().uuidString)", directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            logger.error("an export's folder couldn't be made: \(error.localizedDescription, privacy: .public)")
            return .failed(reason: "its folder couldn't be made")
        }
        let file = folder.appending(path: fileName)
        let launch = RenderJob.Launch(executable: request.executable,
                                      arguments: OpenSCADArguments.render(input: .standardInput, output: file,
                                                                          backend: .manifold, features: request.features),
                                      input: Data(request.text.utf8), workingFolder: request.document.deletingLastPathComponent(),
                                      environment: request.searchPath?.environment ?? [:])
        let result: ProcessResult
        do {
            result = try await RenderJob.start(launch, with: run, else: folder)
        } catch {
            logger.error("OpenSCAD didn't launch: \(error.localizedDescription, privacy: .public)")
            RenderJob.discard(folder)
            return .failed(reason: "OpenSCAD didn't start")
        }
        guard !Task.isCancelled else {
            RenderJob.discard(folder)
            return .stopped
        }
        if let failure = BatchExportJob.failure(of: result, documentName: request.document.lastPathComponent) {
            RenderJob.discard(folder)
            return .failed(reason: failure)
        }
        guard RenderJob.fileSize(of: file) > 0 else {
            RenderJob.discard(folder)
            return .failed(reason: "OpenSCAD wrote nothing")
        }
        return .rendered(file: file, folder: folder, duration: result.duration)
    }
}
