import Foundation
import MeshViewKit

/// One window's renders: at most one running, a new one stopping it; the
/// last outcome kept for the status line, and the last mesh made kept for
/// the model view through any later failure.
@Observable
final class RenderModel {

    private(set) var isRunning = false
    private(set) var outcome: RenderOutcome?
    /// The last mesh a render made, kept until another replaces it.
    private(set) var mesh: MeshV1?
    /// Whether the window is showing what to do about OpenSCAD: set when a
    /// render was asked for without a ready one.
    var needsOpenSCAD = false
    private var task: Task<Void, Never>?

    /// Whether `mesh` is the last render's: once a later one fails, is
    /// empty or is stopped, it's out of date.
    var meshIsCurrent: Bool {
        if case .rendered = outcome { return true }
        return false
    }

    /// Renders `text`, the document at `document`, with `install`, stopping a render already running.
    func start(_ text: String, document: URL?, install: OpenSCADInstall) {
        task?.cancel()
        isRunning = true
        let executable = install.executableURL
        task = Task {
            let outcome = await RenderJob.run(text, document: document, executable: executable)
            guard !Task.isCancelled else { return }
            finish(outcome)
        }
    }

    /// Stops the running render.
    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
        outcome = .stopped
    }

    /// Records how a render ended; a new mesh replaces the one shown.
    func finish(_ outcome: RenderOutcome) {
        if case .rendered(let mesh, _) = outcome { self.mesh = mesh }
        self.outcome = outcome
        isRunning = false
        task = nil
    }
}
