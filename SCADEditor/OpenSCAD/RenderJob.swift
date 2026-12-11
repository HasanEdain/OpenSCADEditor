import Foundation
import MeshViewKit
import os

/// One render of a document's current text through the chosen OpenSCAD:
/// the text given on OpenSCAD's standard input, unsaved edits and all,
/// with its working folder the document's own, so every relative path in
/// it (a `use`, an `import`, one computed at run time) resolves as OpenSCAD
/// resolves it from the saved file. Rendered with Manifold to a binary STL
/// in a fresh temporary folder, also the working folder while the document
/// is unsaved, and the result read as a `RenderOutcome`, the mesh read
/// into memory. Cancelling the task stops OpenSCAD (`ProcessRunner`). The
/// folder is removed before it returns.
nonisolated enum RenderJob {

    /// What one run of OpenSCAD is given.
    struct Launch: Sendable {
        let executable: URL
        let arguments: [String]
        /// The text, on its standard input.
        let input: Data
        let workingFolder: URL
        /// Over the app's own: `OPENSCADPATH` (`LibrarySearchPath`).
        let environment: [String: String]

        func from(_ folder: URL) -> Launch {
            Launch(executable: executable, arguments: arguments, input: input, workingFolder: folder, environment: environment)
        }
    }

    typealias Runner = @Sendable (Launch) async throws -> ProcessResult

    static let processRunner: Runner = {
        try await ProcessRunner.run(executable: $0.executable, arguments: $0.arguments, input: $0.input,
                                    workingFolder: $0.workingFolder, environment: $0.environment)
    }

    /// The document's name in messages while it is unsaved.
    static let untitled = "Untitled.scad"
    static let meshName = "model.stl"
    /// What OpenSCAD 2026.10.31 calls a model read from standard input.
    static let standardInputName = "<stdin>"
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
    /// `executable`, its libraries searched for along `searchPath` as the
    /// editor searches, and the experimental `features` enabled. `@concurrent`,
    /// so reading the mesh happens off the caller's actor: a `nonisolated
    /// async` function would otherwise run on the main actor it is called
    /// from, and a large STL's read would freeze the window.
    @concurrent
    static func run(_ text: String, document: URL?, executable: URL, searchPath: LibrarySearchPath? = nil,
                    features: [String] = [], run: Runner = processRunner) async -> RenderResult {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Render-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { discard(folder) }
        let mesh = folder.appending(path: meshName), name = document?.lastPathComponent ?? untitled
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            logger.error("the render's folder couldn't be made: \(error.localizedDescription, privacy: .public)")
            return RenderResult(outcome: .failed(reason: "its folder couldn't be made"))
        }
        let launch = Launch(executable: executable,
                            arguments: OpenSCADArguments.render(input: .standardInput, output: mesh, backend: .manifold, features: features),
                            input: Data(text.utf8), workingFolder: document?.deletingLastPathComponent() ?? folder,
                            environment: searchPath?.environment ?? [:])
        let result: ProcessResult
        do {
            result = try await start(launch, with: run, else: folder)
        } catch {
            logger.error("OpenSCAD didn't launch: \(error.localizedDescription, privacy: .public)")
            return RenderResult(outcome: .failed(reason: "OpenSCAD didn't start"))
        }
        guard !Task.isCancelled else {
            log(.stopped)
            return RenderResult(outcome: .stopped)
        }
        let outcome = outcome(of: result, mesh: mesh, documentName: name)
        log(outcome)
        let printed = output(of: result, documentName: name)
        let messages = RenderMessages.parse(printed, document: name)
        return RenderResult(outcome: outcome, messages: messages, notEnabled: OpenSCADFeatures.notEnabled(in: printed),
                            unreadFiles: UnreadFile.found(in: printed, document: document))
    }

    /// Runs `launch` from its working folder; if the sandbox won't let it
    /// start there, from `fallback`, where only absolute and library paths
    /// resolve, which is all the app could read from that folder anyway.
    static func start(_ launch: Launch, with run: Runner, else fallback: URL) async throws -> ProcessResult {
        guard launch.workingFolder != fallback else { return try await run(launch) }
        do {
            return try await run(launch)
        } catch {
            logger.notice("OpenSCAD couldn't start in the document's folder, so from a temporary one: \(error.localizedDescription, privacy: .public)")
            return try await run(launch.from(fallback))
        }
    }

    /// What `result` means: OpenSCAD's own words for a failure (`problem`),
    /// else its mesh, which fails with MeshViewKit's reason if it can't be read.
    static func outcome(of result: ProcessResult, mesh: URL, documentName: String) -> RenderOutcome {
        if let problem = problem(of: result, documentName: documentName) { return problem }
        guard fileSize(of: mesh) > 0 else { return .failed(reason: "OpenSCAD wrote no mesh") }
        do {
            let clock = ContinuousClock(), started = clock.now
            let model = try STLReaderV1.mesh(contentsOf: mesh)
            return .rendered(mesh: model, duration: result.duration, read: clock.now - started)
        } catch {
            return .failed(reason: error.localizedDescription)
        }
    }

    /// Why `result` made no model, `.failed` or `.empty`, in OpenSCAD's own
    /// words, `<stdin>` read as the document's name (`documentName`); `nil`
    /// when OpenSCAD exited 0 with no error stopping it. A file OpenSCAD
    /// couldn't read (`UnreadFile`) is a failure's reason over the error
    /// after it, as an unread library fails the render. An error naming its
    /// place wins, as does any error when OpenSCAD exits non-zero; one with
    /// no place from a run that exited 0 (the geometry stage's, its output
    /// written) doesn't fail it, and shows on the status line
    /// (`RenderMessages`). A model with no geometry (exit code 1) is empty,
    /// not failed. Render and Export Variants both read a run through this.
    static func problem(of result: ProcessResult, documentName: String) -> RenderOutcome? {
        let lines = output(of: result, documentName: documentName).split(whereSeparator: \.isNewline).map(String.init)
        guard let exit = result.exitCode else {
            return .failed(reason: "it took longer than \(ProcessRunner.defaultTimeout.formatted(.units(allowed: [.seconds])))")
        }
        if let unread = lines.first(where: { $0.contains(unreadLibrary) }) { return .failed(reason: unread) }
        // An error naming its place stopped evaluation, and what OpenSCAD wrote is
        // only part of the model; one with none comes from the geometry stage
        // (Manifold repairing a mesh) and fails only when OpenSCAD did.
        // A file it couldn't read is the likelier cause of a failure than the
        // error that followed from it (an assert on what the file held).
        let unreadFile = lines.first(where: { UnreadFile.isReadFailure($0) })
        if let error = lines.first(where: { $0.hasPrefix(errorPrefix) && (exit != 0 || $0.contains(placed)) }) {
            return .failed(reason: unreadFile ?? error)
        }
        if lines.contains(where: { $0.contains(emptyModel) }) { return .empty(duration: result.duration) }
        guard exit == 0 else { return .failed(reason: unreadFile ?? lines.last ?? "OpenSCAD exited with code \(exit)") }
        return nil
    }

    /// The size of the file at `url` in bytes, 0 when there is none.
    static func fileSize(of url: URL) -> Int {
        (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.size] as? Int) ?? 0
    }

    /// OpenSCAD's output with `<stdin>` read as the document's own name.
    static func output(of result: ProcessResult, documentName: String) -> String {
        result.output.replacingOccurrences(of: standardInputName, with: documentName)
    }

    /// Removes a render's folder once its mesh is read.
    static func discard(_ folder: URL) {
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
