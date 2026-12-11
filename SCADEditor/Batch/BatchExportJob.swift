import Foundation
import os

/// One file of a batch: the editor's text rendered as Render renders it
/// (`RenderJob`: on standard input, from the document's folder, its
/// libraries and experimental features alike), with one set of a
/// parameter-set file applied, in one format. OpenSCAD writes into a
/// temporary folder of its own, and the file is moved into the output
/// folder only once OpenSCAD succeeded and wrote something, so a failed or
/// stopped render leaves no partial file there, as `Tools/scad-batch` does.
nonisolated enum BatchExportJob {

    /// What one file's render reads and where it goes.
    struct Request: Sendable {
        let file: BatchFile
        /// The model's text, unsaved edits and all.
        let text: String
        /// The saved model, whose folder relative paths start from; `nil` while unsaved.
        let document: URL?
        /// The set file OpenSCAD reads, a copy of the bytes the sets were listed from.
        let setFile: URL
        let folder: URL
        let executable: URL
        let searchPath: LibrarySearchPath?
        let features: [String]
    }

    /// What OpenSCAD 2026.10.31 says when it can't read the set file, before
    /// rendering the defaults and exiting 0 (`Spikes/BatchCLI.md`).
    static let unreadSetFile = "Cannot open Parameter Set"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "batch")

    /// Renders `request`'s file into a fresh folder inside `scratch`, then
    /// moves it into the output folder. `@concurrent`, so a batch's files
    /// render side by side, off the caller's actor.
    @concurrent
    static func run(_ request: Request, scratch: URL, run: RenderJob.Runner = RenderJob.processRunner) async -> BatchFileOutcome {
        let folder = scratch.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { RenderJob.discard(folder) }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            logger.error("a batch file's folder couldn't be made: \(error.localizedDescription, privacy: .public)")
            return .failed(reason: "its folder couldn't be made")
        }
        let rendered = folder.appending(path: request.file.fileName)
        let arguments = OpenSCADArguments.export(input: .standardInput, setFile: request.setFile,
                                                 setName: request.file.setName, output: rendered,
                                                 exportFormat: request.file.format.exportFormat,
                                                 backend: .manifold, features: request.features)
        let launch = RenderJob.Launch(executable: request.executable, arguments: arguments, input: Data(request.text.utf8),
                                      workingFolder: request.document?.deletingLastPathComponent() ?? folder,
                                      environment: request.searchPath?.environment ?? [:])
        let result: ProcessResult
        do {
            result = try await RenderJob.start(launch, with: run, else: folder)
        } catch {
            logger.error("OpenSCAD didn't launch: \(error.localizedDescription, privacy: .public)")
            return .failed(reason: "OpenSCAD didn't start")
        }
        guard !Task.isCancelled else { return .stopped }
        let name = request.document?.lastPathComponent ?? RenderJob.untitled
        if let failure = failure(of: result, documentName: name) { return .failed(reason: failure) }
        guard RenderJob.fileSize(of: rendered) > 0 else { return .failed(reason: "OpenSCAD wrote nothing") }
        return place(rendered, in: request.folder)
    }

    /// Why `result` wrote no file, in OpenSCAD's words, or `nil`. As Render
    /// reads a run (`RenderJob.problem`), but an empty model is a failure
    /// here, as is a set file OpenSCAD couldn't read, which it would
    /// otherwise render as the defaults.
    static func failure(of result: ProcessResult, documentName: String) -> String? {
        let output = RenderJob.output(of: result, documentName: documentName)
        if let unread = output.split(whereSeparator: \.isNewline).first(where: { $0.contains(unreadSetFile) }) {
            return String(unread)
        }
        switch RenderJob.problem(of: result, documentName: documentName) {
        case .failed(let reason): return reason
        case .empty: return "the model is empty"
        case .rendered, .stopped, nil: return nil
        }
    }

    /// Moves `rendered` into `folder` under its own name, replacing a file
    /// already there.
    private static func place(_ rendered: URL, in folder: URL) -> BatchFileOutcome {
        let destination = folder.appending(path: rendered.lastPathComponent)
        do {
            if FileManager.default.fileExists(atPath: destination.path(percentEncoded: false)) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: rendered)
            } else {
                try FileManager.default.moveItem(at: rendered, to: destination)
            }
            return .written
        } catch {
            logger.error("a batch file couldn't be moved into place: \(error.localizedDescription, privacy: .public)")
            return .failed(reason: "it couldn't be written: \(error.localizedDescription)")
        }
    }
}
