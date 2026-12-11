import Foundation
import MeshViewKit
import os

/// One render of a document's current text through the chosen OpenSCAD:
/// the text (`RenderSource`) written to a fresh temporary folder under the
/// document's own name (so OpenSCAD's messages name it), rendered
/// with Manifold to a binary STL beside it, and the result read as a
/// `RenderOutcome`, the mesh read into memory. Cancelling the task stops
/// OpenSCAD (`ProcessRunner`). The folder is removed before it returns.
nonisolated enum RenderJob {

    typealias Runner = @Sendable (URL, [String]) async throws -> ProcessResult

    /// The copy's name while the document is unsaved.
    static let untitled = "Untitled.scad"
    static let meshName = "model.stl"
    /// What OpenSCAD 2026.10.31 prints when a `use` or `include` can't be
    /// read (`Can't open library 'Library/Library.scad'.`): it carries on
    /// without the file, so the render is wrong, not partial.
    static let unreadLibrary = "Can't open library"
    static let errorPrefix = "ERROR:"
    /// What an error naming its file and line says (`in file Box.scad, line 3`).
    static let placed = " in file "
    /// Printed for a model with no geometry, exit code 1, and after any error too.
    static let emptyModel = "Current top level object is empty"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "render")

    /// Renders `text`, the document at `document` (`nil` while unsaved), with
    /// `executable`. `@concurrent`, so writing the copy and reading the mesh
    /// happen off the caller's actor: a `nonisolated async` function would
    /// otherwise run on the main actor it is called from, and a large STL's
    /// read would freeze the window.
    @concurrent
    static func run(_ text: String, document: URL?, executable: URL, features: [String] = [],
                    run: Runner = { try await ProcessRunner.run(executable: $0, arguments: $1) }) async -> RenderResult {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Render-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { discard(folder) }
        let input = folder.appending(path: document?.lastPathComponent ?? untitled), mesh = folder.appending(path: meshName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try RenderSource.text(text, document: document).write(to: input, atomically: true, encoding: .utf8)
        } catch {
            logger.error("the render's copy couldn't be written: \(error.localizedDescription, privacy: .public)")
            return RenderResult(outcome: .failed(reason: "its copy of the text couldn't be written"))
        }
        let result: ProcessResult
        do {
            result = try await run(executable, OpenSCADArguments.render(input: input, output: mesh, backend: .manifold,
                                                                features: features))
        } catch {
            logger.error("OpenSCAD didn't launch: \(error.localizedDescription, privacy: .public)")
            return RenderResult(outcome: .failed(reason: "OpenSCAD didn't start"))
        }
        guard !Task.isCancelled else {
            log(.stopped)
            return RenderResult(outcome: .stopped)
        }
        let outcome = outcome(of: result, mesh: mesh, copy: input)
        log(outcome)
        let printed = output(of: result, copy: input)
        let messages = RenderMessages.parse(printed, document: input.lastPathComponent)
        return RenderResult(outcome: outcome, messages: messages, notEnabled: OpenSCADFeatures.notEnabled(in: printed))
    }

    /// What `result` means: OpenSCAD's own words for a failure, the copy's
    /// folder taken off its name, so it reads as the document's. OpenSCAD
    /// writes that folder relative to its working folder (the app's
    /// container), so any path ending in it is the copy's. An error naming
    /// its place wins, as does any error when OpenSCAD exits non-zero; one
    /// with no place from a run that exited 0 (the geometry stage's, its mesh
    /// written) doesn't fail it, and shows on the status line
    /// (`RenderMessages`). A model with no geometry (exit code 1) is empty, not failed. A mesh
    /// that can't be read fails with MeshViewKit's reason.
    static func outcome(of result: ProcessResult, mesh: URL, copy: URL) -> RenderOutcome {
        let lines = output(of: result, copy: copy).split(whereSeparator: \.isNewline).map(String.init)
        guard let exit = result.exitCode else {
            return .failed(reason: "it took longer than \(ProcessRunner.defaultTimeout.formatted(.units(allowed: [.seconds])))")
        }
        if let unread = lines.first(where: { $0.contains(unreadLibrary) }) { return .failed(reason: unread) }
        // An error naming its place stopped evaluation, and what OpenSCAD wrote is
        // only part of the model; one with none comes from the geometry stage
        // (Manifold repairing a mesh) and fails only when OpenSCAD did.
        if let error = lines.first(where: { $0.hasPrefix(errorPrefix) && (exit != 0 || $0.contains(placed)) }) {
            return .failed(reason: error)
        }
        if lines.contains(where: { $0.contains(emptyModel) }) { return .empty(duration: result.duration) }
        guard exit == 0 else { return .failed(reason: lines.last ?? "OpenSCAD exited with code \(exit)") }
        let size = (try? FileManager.default.attributesOfItem(atPath: mesh.path(percentEncoded: false))[.size] as? Int) ?? 0
        guard size > 0 else { return .failed(reason: "OpenSCAD wrote no mesh") }
        do {
            let clock = ContinuousClock(), started = clock.now
            let model = try STLReaderV1.mesh(contentsOf: mesh)
            return .rendered(mesh: model, duration: result.duration, read: clock.now - started)
        } catch {
            return .failed(reason: error.localizedDescription)
        }
    }

    /// OpenSCAD's output with the copy's folder taken off every path to it,
    /// so a message names the copy as the document's own file.
    static func output(of result: ProcessResult, copy: URL) -> String {
        let folder = NSRegularExpression.escapedPattern(for: copy.deletingLastPathComponent().lastPathComponent + "/")
        return result.output.replacingOccurrences(of: #"[^\s"']*"# + folder, with: "", options: .regularExpression)
    }

    /// Removes a render's folder once its mesh is read.
    private static func discard(_ folder: URL) {
        do {
            try FileManager.default.removeItem(at: folder)
        } catch {
            logger.error("a render's folder couldn't be removed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func log(_ outcome: RenderOutcome) {
        let (name, ms, readMs): (String, Int, Int) = switch outcome {
        case .rendered(_, let duration, let read): ("rendered", milliseconds(duration), milliseconds(read))
        case .empty(let duration): ("empty", milliseconds(duration), 0)
        case .failed: ("failed", 0, 0)
        case .stopped: ("stopped", 0, 0)
        }
        let json = #"{"event": "render.finished", "v": 1, "outcome": "\#(name)", "ms": \#(ms), "readMs": \#(readMs)}"#
        logger.notice("\(json, privacy: .public)")
    }

    private static func milliseconds(_ duration: Duration) -> Int {
        Int(duration.components.seconds * 1_000) + Int(duration.components.attoseconds / 1_000_000_000_000_000)
    }
}
