import Foundation
import MeshViewKit

/// One window's renders: at most one running, a new one stopping it; the
/// last outcome kept for the status line, and the last mesh made kept for
/// the model view through any later failure. Once the model view draws a
/// new mesh, how long after OpenSCAD that took is kept too.
@Observable
final class RenderModel {

    private(set) var isRunning = false
    private(set) var outcome: RenderOutcome?
    /// The last finished render's messages (`RenderMessages`), and the text
    /// it rendered, which their lines number.
    private(set) var messages: RenderMessages = .none
    private(set) var renderedText = ""
    /// The built-ins the last render said need a feature that wasn't enabled.
    private(set) var notEnabled: [String] = []
    /// The files the last render couldn't read for want of a grant.
    private(set) var unreadFiles: [UnreadFile] = []
    /// The last mesh a render made, kept until another replaces it.
    private(set) var mesh: MeshV1?
    /// Whether the window is showing what to do about OpenSCAD: set when a
    /// render was asked for without a ready one.
    var needsOpenSCAD = false
    /// How long after OpenSCAD finished the last render's model reached the
    /// screen: reading its STL, then from the render ending to its first
    /// frame. `nil` until it is drawn.
    private(set) var shownAfter: Duration?
    /// How many renders have finished: it changes with every one, even one
    /// ending exactly as the one before did.
    private(set) var finishedCount = 0
    /// A finished render's mesh not yet drawn: when it finished, and its read time.
    private var awaitingShown: (finished: ContinuousClock.Instant, read: Duration)?
    private var task: Task<Void, Never>?
    private let clock = ContinuousClock()

    /// Whether `mesh` is the last render's: once a later one fails, is
    /// empty or is stopped, it's out of date.
    var meshIsCurrent: Bool {
        if case .rendered = outcome { return true }
        return false
    }

    /// Renders `text`, the document at `document`, with `install` and the
    /// experimental `features` enabled, stopping a render already running.
    /// OpenSCAD searches for libraries where the editor does.
    func start(_ text: String, document: URL?, install: OpenSCADInstall, features: [String] = []) {
        task?.cancel()
        isRunning = true
        shownAfter = nil
        awaitingShown = nil
        let executable = install.executableURL
        let searchPath = LibrarySearchPath(openscad: install.bundleURL)
        task = Task {
            let result = await RenderJob.run(text, document: document, executable: executable, searchPath: searchPath,
                                             features: features)
            guard !Task.isCancelled else { return }
            finish(result.outcome, messages: result.messages, text: text, notEnabled: result.notEnabled,
                   unreadFiles: result.unreadFiles)
        }
    }

    /// Stops the running render.
    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
        outcome = .stopped
    }

    /// Records how a render of `text` ended, and its messages; a new mesh
    /// replaces the one shown.
    func finish(_ outcome: RenderOutcome, messages: RenderMessages = .none, text: String = "", notEnabled: [String] = [],
                unreadFiles: [UnreadFile] = []) {
        self.messages = messages
        self.unreadFiles = unreadFiles
        self.notEnabled = notEnabled
        renderedText = text
        shownAfter = nil
        awaitingShown = nil
        if case .rendered(let mesh, _, let read) = outcome {
            // The same mesh again is already on screen: the view has nothing
            // new to draw, so it is shown once it is read.
            if mesh == self.mesh {
                shownAfter = read
            } else {
                awaitingShown = (clock.now, read)
            }
            self.mesh = mesh
        }
        self.outcome = outcome
        finishedCount += 1
        isRunning = false
        task = nil
    }

    /// The model view drew the last render's mesh. Only the first frame
    /// after a render counts; later ones (a color change) don't move it.
    func meshShown() {
        guard let awaiting = awaitingShown else { return }
        awaitingShown = nil
        shownAfter = awaiting.read + (clock.now - awaiting.finished)
    }
}
