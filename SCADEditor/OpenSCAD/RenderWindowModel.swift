import AppKit
import MeshViewKit

/// The one Render window every file shares: how the last render of any
/// file ended, which the window shows while renders show in their own
/// window (`ModelViewPlacement.window`). Each render replaces the one
/// before, whichever file it came from; one that fails or is empty shows
/// that, with no model, until a render makes one again. A stopped render
/// isn't a result, so it changes nothing.
@Observable
final class RenderWindowModel {

    static let windowID = "render"
    static let title = "Render"
    /// The window's saved size and place (`WindowFrameAutosave`).
    static let frameName = "render.window.v1"
    /// Whether the window was open when the app last quit, in the app's key-value storage.
    static let openKey = "render.window.open.v1"

    /// Whether the window opens at launch: when it was open at quit and
    /// renders still show in it. It opens empty, the last model being gone.
    static func opensAtLaunch(placement: ModelViewPlacement, wasOpen: Bool) -> Bool {
        placement == .window && wasOpen
    }

    /// A render the window can show: one that ended, not one stopped.
    struct Shown: Equatable {
        let fileName: String
        let outcome: RenderOutcome

        /// `nil` for a stopped render, which has nothing to show.
        init?(fileName: String, outcome: RenderOutcome) {
            if case .stopped = outcome { return nil }
            self.fileName = fileName
            self.outcome = outcome
        }

        /// The model, when the render made one.
        var mesh: MeshV1? {
            if case .rendered(let mesh, _, _) = outcome { return mesh }
            return nil
        }
    }

    /// The last render shown; `nil` before any.
    private(set) var shown: Shown?
    /// Whether the window is open, so a render opens it only when it isn't.
    private(set) var isOpen = false
    /// Where whether it's open is kept for the next launch.
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The window's title: the file it shows.
    var windowTitle: String {
        shown.map { "\(Self.title) — \($0.fileName)" } ?? Self.title
    }

    /// The render's own window, told when its mesh reaches the screen.
    private weak var source: RenderModel?
    /// The window that had the keyboard when this one was opened, given it back once it's open.
    private weak var keyWindow: NSWindow?

    /// Shows how a file's render ended, replacing what was shown. Returns
    /// whether it did: a stopped render doesn't.
    @discardableResult
    func show(_ outcome: RenderOutcome, fileName: String, from source: RenderModel? = nil) -> Bool {
        guard let shown = Shown(fileName: fileName, outcome: outcome) else { return false }
        self.shown = shown
        self.source = source
        return true
    }

    /// The model view drew the shown mesh.
    func meshShown() {
        source?.meshShown()
    }

    /// About to open the window: `window` keeps the keyboard, so a render
    /// finishing mid-typing doesn't take it.
    func opening(returningKeyTo window: NSWindow?) {
        keyWindow = window
    }

    /// The window is open: gives the keyboard back to the window that had it.
    func opened() {
        setOpen(true)
        guard let window = keyWindow else { return }
        keyWindow = nil
        // After this update, once the new window has made itself key.
        DispatchQueue.main.async { window.makeKey() }
    }

    /// The window closed: by the user, or because renders stopped showing
    /// in it. Quitting closes no window this way, so a window open at quit
    /// is still recorded as open.
    func closed() {
        setOpen(false)
    }

    private func setOpen(_ open: Bool) {
        isOpen = open
        defaults.set(open, forKey: Self.openKey)
    }
}
