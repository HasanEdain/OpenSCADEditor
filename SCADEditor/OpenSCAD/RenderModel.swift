import Foundation

/// One window's renders: at most one running, a new one stopping it; the
/// last outcome kept for the status line, and its folder (with the mesh)
/// removed when a newer outcome replaces it.
@Observable
final class RenderModel {

    private(set) var isRunning = false
    private(set) var outcome: RenderOutcome?
    private var task: Task<Void, Never>?
    private var folder: URL?

    /// Renders `text`, the document at `document`, with `install`, stopping a render already running.
    func start(_ text: String, document: URL?, install: OpenSCADInstall) {
        task?.cancel()
        isRunning = true
        let executable = install.executableURL
        task = Task {
            let (outcome, folder) = await RenderJob.run(text, document: document, executable: executable)
            guard !Task.isCancelled else {
                if let folder { RenderJob.discard(folder) }
                return
            }
            finish(outcome, folder: folder)
        }
    }

    /// Stops the running render.
    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
        outcome = .stopped
    }

    private func finish(_ outcome: RenderOutcome, folder: URL?) {
        if let old = self.folder { RenderJob.discard(old) }
        self.folder = folder
        self.outcome = outcome
        isRunning = false
        task = nil
    }
}
