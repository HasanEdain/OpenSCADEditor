import Foundation
import os

/// One window's Export STL: at most one running, Stop ending it, the last
/// outcome kept for the status line until it is dismissed. A finished
/// render replaces the destination file, which is then remembered for the
/// model (`ExportedFileStore`), its bookmark made again, as an atomic
/// replace leaves the old one stale.
@Observable
final class ModelExportModel {

    /// Where an export goes, and whether reaching it needs a bookmark's scope opened.
    struct Destination: Equatable {
        let url: URL
        /// `true` for a remembered file's bookmark, `false` for a save panel's choice.
        let isScoped: Bool
    }

    private(set) var isRunning = false
    private(set) var outcome: ModelExportOutcome?
    private var task: Task<Void, Never>?

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "export")

    /// Renders `request` and places it at `destination`, remembering it as
    /// `model`'s export in `store`.
    func start(_ request: ModelExportJob.Request, to destination: Destination, model: URL, store: ExportedFileStore,
               run: @escaping RenderJob.Runner = RenderJob.processRunner) {
        task?.cancel()
        isRunning = true
        outcome = nil
        task = Task {
            let result = await ModelExportJob.run(request, run: run)
            guard !Task.isCancelled else { return }
            finish(place(result, at: destination, model: model, store: store))
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
        outcome = .stopped
    }

    /// Waits for the export running, if any, to finish.
    func finished() async {
        await task?.value
    }

    /// Clears the status line.
    func dismiss() {
        guard !isRunning else { return }
        outcome = nil
    }

    private func finish(_ outcome: ModelExportOutcome) {
        self.outcome = outcome
        isRunning = false
        task = nil
        let name = switch outcome {
        case .exported: "exported"
        case .failed: "failed"
        case .stopped: "stopped"
        }
        Self.logger.notice("\(#"{"event": "export.finished", "v": 1, "outcome": "\#(name)"}"#, privacy: .public)")
    }

    /// What `result` comes to once placed: the file swapped in and remembered, or why not.
    private func place(_ result: ModelExportJob.Result, at destination: Destination, model: URL,
                       store: ExportedFileStore) -> ModelExportOutcome {
        switch result {
        case .failed(let reason): return .failed(reason: reason)
        case .stopped: return .stopped
        case .rendered(let file, let folder, let duration):
            defer { RenderJob.discard(folder) }
            let opened = destination.isScoped && destination.url.startAccessingSecurityScopedResource()
            defer { if opened { destination.url.stopAccessingSecurityScopedResource() } }
            do {
                try ExportedFilePlacement.place(file, at: destination.url)
            } catch {
                Self.logger.error("an export couldn't be placed: \(error.localizedDescription, privacy: .public)")
                return .failed(reason: "it couldn't be written: \(error.localizedDescription)")
            }
            do {
                store.remember(try ExportedFile.remembering(destination.url), for: model)
            } catch {
                // Written, but the next export asks where again.
                Self.logger.error("an export's file couldn't be remembered: \(error.localizedDescription, privacy: .public)")
            }
            return .exported(fileName: destination.url.lastPathComponent, duration: duration)
        }
    }
}
