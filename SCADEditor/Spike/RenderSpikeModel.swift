#if DEBUG
import Foundation
import Observation

/// Drives `spike-render-cli`: locate OpenSCAD, check it, and render .scad
/// files from the sandbox under a single-file grant and a folder grant,
/// timing each backend. Every outcome goes into the report.
@Observable
final class RenderSpikeModel {

    private(set) var report = SpikeReport(fileName: "RenderCLI.txt")
    private(set) var install: OpenSCADInstall?
    private(set) var isBusy = false

    private let store: BookmarkStore

    init(store: BookmarkStore = BookmarkStore(key: BookmarkStore.openSCADKey)) {
        self.store = store
    }

    /// Reopens the OpenSCAD located on an earlier run, if any.
    func restore() async {
        guard install == nil, let url = store.resolve() else { return }
        report.add("Reopened the saved OpenSCAD at \(url.path(percentEncoded: false))")
        await probe(OpenSCADInstall(bundleURL: url))
    }

    func locate() async {
        guard let url = SpikePanels.chooseOpenSCAD() else { return }
        do {
            try store.save(url)
        } catch {
            report.add("FAIL: couldn't remember OpenSCAD: \(error.localizedDescription)")
        }
        await probe(OpenSCADInstall(bundleURL: url))
    }

    func renderFile() async {
        guard let file = SpikePanels.chooseFile() else { return }
        report.add("— Single-file grant: \(file.lastPathComponent)")
        await render([file])
    }

    func renderFolder() async {
        guard let folder = SpikePanels.chooseFolder() else { return }
        let files = Self.scadFiles(in: folder)
        report.add("— Folder grant: \(folder.lastPathComponent), \(files.count) file(s)")
        await render(files)
    }

    /// The .scad files directly inside `folder`, by name.
    nonisolated static func scadFiles(in folder: URL) -> [URL] {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)) ?? []
        return contents.filter { $0.pathExtension == "scad" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func probe(_ candidate: OpenSCADInstall) async {
        isBusy = true
        defer { isBusy = false }
        let result = await withAccess(to: candidate) {
            try await ProcessRunner.run(executable: candidate.executableURL,
                                        arguments: OpenSCADArguments.version())
        }
        report.add("Executable present: \(candidate.hasExecutable); quarantined: \(candidate.isQuarantined)")
        switch result {
        case .success(let run):
            let version = OpenSCADVersion.parse(run.output) ?? "unreadable"
            report.add("--version: exit \(run.exitCode.map(String.init) ?? "stopped"), version \(version), "
                       + "supported: \(OpenSCADVersion.isSupported(run.output))")
            install = candidate
        case .failure(let error):
            report.add("FAIL: --version didn't launch: \(error.localizedDescription)")
            install = nil
        }
    }

    private func render(_ files: [URL]) async {
        guard let install else {
            report.add("FAIL: locate OpenSCAD first")
            return
        }
        isBusy = true
        defer { isBusy = false }
        for file in files {
            for backend in RenderBackend.allCases {
                await render(file, with: backend, using: install)
            }
        }
    }

    private func render(_ file: URL, with backend: RenderBackend, using install: OpenSCADInstall) async {
        let output = FileManager.default.temporaryDirectory
            .appending(path: "\(file.deletingPathExtension().lastPathComponent).\(backend.rawValue).stl")
        try? FileManager.default.removeItem(at: output)
        let result = await withAccess(to: install) {
            try await ProcessRunner.run(executable: install.executableURL,
                                        arguments: OpenSCADArguments.render(input: .file(file), output: output,
                                                                            backend: backend))
        }
        switch result {
        case .success(let run):
            let wrote = FileManager.default.fileExists(atPath: output.path(percentEncoded: false))
            report.add("\(file.lastPathComponent) [\(backend.rawValue)]: exit \(run.exitCode.map(String.init) ?? "stopped"), "
                       + "\(Self.seconds(run.duration)) s, STL written: \(wrote)")
            for line in Self.problems(in: run.output) { report.add("    \(line)") }
        case .failure(let error):
            report.add("FAIL: \(file.lastPathComponent) [\(backend.rawValue)] didn't launch: \(error.localizedDescription)")
        }
    }

    /// Runs `work` with the install's security scope open.
    private func withAccess(
        to install: OpenSCADInstall, _ work: () async throws -> ProcessResult
    ) async -> Result<ProcessResult, any Error> {
        let accessing = install.bundleURL.startAccessingSecurityScopedResource()
        defer { if accessing { install.bundleURL.stopAccessingSecurityScopedResource() } }
        do {
            return .success(try await work())
        } catch {
            return .failure(error)
        }
    }

    /// OpenSCAD's WARNING, ERROR and "Can't open" lines, which say why a
    /// render failed.
    nonisolated static func problems(in output: String) -> [String] {
        output.split(separator: "\n").map(String.init).filter {
            $0.hasPrefix("WARNING") || $0.hasPrefix("ERROR") || $0.localizedCaseInsensitiveContains("can't open")
        }
    }

    nonisolated static func seconds(_ duration: Duration) -> String {
        let (seconds, attoseconds) = duration.components
        return String(format: "%.3f", Double(seconds) + Double(attoseconds) / 1e18)
    }
}
#endif
