#if DEBUG
import Foundation

/// `spike-related-file`: can the sandboxed app write `box.json` and
/// `box.stl` beside the `box.scad` the user opened, with no folder granted,
/// through related file access? Each probe returns lines for the report
/// (`Spikes/RelatedFile.md`). Run on a throwaway copy in a folder no grant
/// covers: it writes and replaces `box.json` and `box.stl` there.
nonisolated enum RelatedFileSpike {

    /// What a run needs from the front window.
    struct Setup: Sendable {
        /// The saved model, the primary item.
        let document: URL
        let text: String
        let executable: URL
        let searchPath: LibrarySearchPath?
        let features: [String]
    }

    /// The JSON written and read back.
    static let json = Data(#"{"parameterSets": {"spike": {"width": "40"}}, "fileFormatVersion": "1"}"#.utf8)

    @concurrent
    static func run(_ setup: Setup) async -> [String] {
        let jsonURL = setup.document.deletingPathExtension().appendingPathExtension("json")
        let stlURL = setup.document.deletingPathExtension().appendingPathExtension("stl")
        var lines = ["Run \(Date.now.formatted(.iso8601)) on \(setup.document.lastPathComponent)"]
        lines += control(jsonURL)
        lines += coordinatedJSON(jsonURL, primary: setup.document)
        lines.append("After the presenter is removed, a plain read of \(jsonURL.lastPathComponent): "
                     + outcome { _ = try Data(contentsOf: jsonURL) })
        guard let rendered = await render(setup) else {
            lines.append("STL: OpenSCAD wrote no STL to a temporary file; STL probes skipped")
            return lines
        }
        let size = (try? rendered.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        lines.append("STL: OpenSCAD wrote \(size) bytes to a temporary file")
        lines += placed(copy(of: rendered), at: stlURL, primary: setup.document, pass: "first (no STL yet, or one left over)")
        lines += placed(copy(of: rendered), at: stlURL, primary: setup.document, pass: "second (replacing)")
        lines += await childWrites(setup, to: stlURL)
        return lines
    }

    /// With no presenter: a direct write, which the sandbox should refuse.
    /// If it is allowed, the folder is reachable already and the run proves nothing.
    private static func control(_ url: URL) -> [String] {
        let result = outcome { try json.write(to: url) }
        return ["Control, a plain write of \(url.lastPathComponent) with no presenter: \(result)"
                + (result == "ok" ? " — VOID: the folder is already writable; use a folder no grant covers" : "")]
    }

    /// `box.json` written, then read back, through a coordinator working for its presenter.
    private static func coordinatedJSON(_ url: URL, primary: URL) -> [String] {
        let presenter = RelatedFilePresenter(secondary: url, primary: primary)
        NSFileCoordinator.addFilePresenter(presenter)
        defer { NSFileCoordinator.removeFilePresenter(presenter) }
        let coordinator = NSFileCoordinator(filePresenter: presenter)
        let write = coordinated { error in
            var inner = "ok"
            coordinator.coordinate(writingItemAt: url, options: .forReplacing, error: error) { target in
                inner = outcome { try json.write(to: target) }
            }
            return inner
        }
        var read: Data?
        let readResult = coordinated { error in
            var inner = "ok"
            coordinator.coordinate(readingItemAt: url, options: [], error: error) { target in
                inner = outcome { read = try Data(contentsOf: target) }
            }
            return inner
        }
        return ["JSON coordinated write: \(write)",
                "JSON coordinated read: \(readResult)" + (read == json ? ", the bytes written" : read == nil ? "" : ", DIFFERENT bytes")]
    }

    /// Moves `rendered` into place as `url` through a coordinator working for
    /// its presenter: `replaceItemAt` over an existing file, else a move.
    private static func placed(_ rendered: URL?, at url: URL, primary: URL, pass: String) -> [String] {
        guard let rendered else { return ["STL \(pass): the temporary copy couldn't be made"] }
        let presenter = RelatedFilePresenter(secondary: url, primary: primary)
        NSFileCoordinator.addFilePresenter(presenter)
        defer { NSFileCoordinator.removeFilePresenter(presenter) }
        let before = inode(of: url)
        var method = "move"
        let result = coordinated { error in
            var inner = "ok"
            NSFileCoordinator(filePresenter: presenter).coordinate(writingItemAt: url, options: .forReplacing, error: error) { target in
                if FileManager.default.fileExists(atPath: target.path(percentEncoded: false)) {
                    method = "replaceItemAt"
                    inner = outcome { _ = try FileManager.default.replaceItemAt(target, withItemAt: rendered) }
                    if inner != "ok" {
                        method = "replaceItemAt failed (\(inner)); remove then move"
                        inner = outcome {
                            try FileManager.default.removeItem(at: target)
                            try FileManager.default.moveItem(at: rendered, to: target)
                        }
                    }
                } else {
                    inner = outcome { try FileManager.default.moveItem(at: rendered, to: target) }
                }
            }
            return inner
        }
        return ["STL \(pass), \(method): \(result); inode \(before.map(String.init) ?? "none") → \(inode(of: url).map(String.init) ?? "none")"]
    }

    /// OpenSCAD, the app's child, told to write `url` itself while a presenter for it is registered.
    private static func childWrites(_ setup: Setup, to url: URL) async -> [String] {
        let presenter = RelatedFilePresenter(secondary: url, primary: setup.document)
        NSFileCoordinator.addFilePresenter(presenter)
        defer { NSFileCoordinator.removeFilePresenter(presenter) }
        let before = inode(of: url)
        let result = await launch(setup, output: url)
        return ["OpenSCAD writing \(url.lastPathComponent) itself: exit \(result?.exitCode.map(String.init) ?? "none"); inode "
                + "\(before.map(String.init) ?? "none") → \(inode(of: url).map(String.init) ?? "none")"
                + (result?.output.split(whereSeparator: \.isNewline).last.map { "; last line: \($0)" } ?? "")]
    }

    /// The model rendered as Render renders it, to a binary STL in a temporary folder.
    private static func render(_ setup: Setup) async -> URL? {
        let folder = FileManager.default.temporaryDirectory.appending(path: "RelatedFileSpike-\(UUID().uuidString)", directoryHint: .isDirectory)
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
        let output = folder.appending(path: "model.stl")
        let result = await launch(setup, output: output, fallback: folder)
        return result?.succeeded == true && RenderJob.fileSize(of: output) > 0 ? output : nil
    }

    private static func launch(_ setup: Setup, output: URL, fallback: URL? = nil) async -> ProcessResult? {
        let launch = RenderJob.Launch(executable: setup.executable,
                                      arguments: OpenSCADArguments.render(input: .standardInput, output: output,
                                                                          backend: .manifold, features: setup.features),
                                      input: Data(setup.text.utf8), workingFolder: setup.document.deletingLastPathComponent(),
                                      environment: setup.searchPath?.environment ?? [:])
        return try? await RenderJob.start(launch, with: RenderJob.processRunner,
                                          else: fallback ?? FileManager.default.temporaryDirectory)
    }

    /// A copy of `rendered` beside it, so each pass moves a file of its own.
    private static func copy(of rendered: URL) -> URL? {
        let copy = rendered.deletingLastPathComponent().appending(path: "\(UUID().uuidString).stl")
        return (try? FileManager.default.copyItem(at: rendered, to: copy)) != nil ? copy : nil
    }

    private static func inode(of url: URL) -> UInt64? {
        (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)))?[.systemFileNumber] as? UInt64
    }

    /// "ok", or the error `body` threw.
    private static func outcome(_ body: () throws -> Void) -> String {
        do {
            try body()
            return "ok"
        } catch {
            return "FAILED: \(error.localizedDescription)"
        }
    }

    /// The accessor's own outcome, or the coordinator's error if it never ran.
    private static func coordinated(_ body: (NSErrorPointer) -> String) -> String {
        var error: NSError?
        let inner = body(&error)
        if let error { return "FAILED (coordinator): \(error.localizedDescription)" }
        return inner
    }
}
#endif
