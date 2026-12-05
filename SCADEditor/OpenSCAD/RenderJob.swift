import Foundation
import os

/// One render of a document's current text through the chosen OpenSCAD:
/// the text (`RenderSource`) written to a fresh temporary folder under the
/// document's own name (so OpenSCAD's messages name it), rendered
/// with Manifold to an ASCII STL beside it, and the result read as a
/// `RenderOutcome`. Cancelling the task stops OpenSCAD (`ProcessRunner`).
/// The folder holds the mesh until the caller removes it (`discard`).
nonisolated enum RenderJob {

    typealias Runner = @Sendable (URL, [String]) async throws -> ProcessResult

    /// The copy's name while the document is unsaved.
    static let untitled = "Untitled.scad"
    static let meshName = "model.stl"
    /// What OpenSCAD 2026.10.31 prints when a `use` or `include` can't be
    /// read (`Can't open library 'Library/Library.scad'.`): it carries on
    /// without the file, so the render is wrong, not partial.
    static let unreadLibrary = "Can't open library"
    /// Printed for a model with no geometry, exit code 1, and after any error too.
    static let emptyModel = "Current top level object is empty"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "render")

    /// Renders `text`, the document at `document` (`nil` while unsaved), with
    /// `executable`; the outcome and the folder it used.
    static func run(_ text: String, document: URL?, executable: URL,
                    run: Runner = { try await ProcessRunner.run(executable: $0, arguments: $1) }) async -> (RenderOutcome, URL?) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Render-\(UUID().uuidString)", directoryHint: .isDirectory)
        let input = folder.appending(path: document?.lastPathComponent ?? untitled), mesh = folder.appending(path: meshName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try RenderSource.text(text, document: document).write(to: input, atomically: true, encoding: .utf8)
        } catch {
            logger.error("the render's copy couldn't be written: \(error.localizedDescription, privacy: .public)")
            return (.failed(reason: "its copy of the text couldn't be written"), folder)
        }
        let result: ProcessResult
        do {
            result = try await run(executable, OpenSCADArguments.render(input: input, output: mesh, backend: .manifold))
        } catch {
            logger.error("OpenSCAD didn't launch: \(error.localizedDescription, privacy: .public)")
            return (.failed(reason: "OpenSCAD didn't start"), folder)
        }
        let outcome = Task.isCancelled ? .stopped : outcome(of: result, mesh: mesh, copy: input)
        log(outcome)
        return (outcome, folder)
    }

    /// What `result` means: OpenSCAD's own words for a failure, the copy's
    /// folder taken off its name, so it reads as the document's. OpenSCAD
    /// writes that folder relative to its working folder (the app's
    /// container), so any path ending in it is the copy's. An error wins; a
    /// model with no geometry (exit code 1) is empty, not failed.
    static func outcome(of result: ProcessResult, mesh: URL, copy: URL) -> RenderOutcome {
        let folder = NSRegularExpression.escapedPattern(for: copy.deletingLastPathComponent().lastPathComponent + "/")
        let output = result.output.replacingOccurrences(of: #"[^\s"']*"# + folder, with: "", options: .regularExpression)
        let lines = output.split(whereSeparator: \.isNewline).map(String.init)
        guard let exit = result.exitCode else {
            return .failed(reason: "it took longer than \(ProcessRunner.defaultTimeout.formatted(.units(allowed: [.seconds])))")
        }
        if let unread = lines.first(where: { $0.contains(unreadLibrary) }) { return .failed(reason: unread) }
        if let error = lines.first(where: { $0.hasPrefix("ERROR:") }) { return .failed(reason: error) }
        if lines.contains(where: { $0.contains(emptyModel) }) { return .empty(duration: result.duration) }
        guard exit == 0 else { return .failed(reason: lines.last ?? "OpenSCAD exited with code \(exit)") }
        let size = (try? FileManager.default.attributesOfItem(atPath: mesh.path(percentEncoded: false))[.size] as? Int) ?? 0
        guard size > 0 else { return .failed(reason: "OpenSCAD wrote no mesh") }
        return .rendered(mesh: mesh, duration: result.duration)
    }

    /// Removes a render's folder, once its mesh is no longer shown.
    static func discard(_ folder: URL) {
        do {
            try FileManager.default.removeItem(at: folder)
        } catch {
            logger.error("a render's folder couldn't be removed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func log(_ outcome: RenderOutcome) {
        let (name, ms): (String, Int) = switch outcome {
        case .rendered(_, let duration): ("rendered", milliseconds(duration))
        case .empty(let duration): ("empty", milliseconds(duration))
        case .failed: ("failed", 0)
        case .stopped: ("stopped", 0)
        }
        let json = #"{"event": "render.finished", "v": 1, "outcome": "\#(name)", "ms": \#(ms)}"#
        logger.notice("\(json, privacy: .public)")
    }

    private static func milliseconds(_ duration: Duration) -> Int {
        Int(duration.components.seconds * 1_000) + Int(duration.components.attoseconds / 1_000_000_000_000_000)
    }
}
