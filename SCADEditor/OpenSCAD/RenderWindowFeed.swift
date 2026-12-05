import AppKit
import SwiftUI

/// Sends a document window's finished renders to the shared Render window
/// (`RenderWindowModel`), whatever the placement, so choosing the window
/// later shows the last render. While renders show in their own window,
/// a finished render opens it if it's closed, as choosing that placement
/// does when there is a render to show; either way the keyboard stays
/// where it was. The first editor window after launch reopens it if it was
/// open at quit.
struct RenderWindowFeed: ViewModifier {

    let renders: RenderModel
    let fileURL: URL?

    @Environment(RenderWindowModel.self) private var renderWindow
    @Environment(\.openWindow) private var openWindow
    @AppStorage(ModelViewPlacement.storageKey) private var placement = ModelViewPlacement.standard

    /// The name an unsaved document's render is shown under.
    static let untitled = "Untitled"

    func body(content: Content) -> some View {
        content
            .onAppear {
                // The first editor window after launch reopens the window, if it was open at quit.
                if renderWindow.takeLaunchOpening() { open() }
            }
            .onChange(of: renders.finishedCount) { feed() }
            .onChange(of: placement) {
                if placement == .window, renderWindow.shown != nil { open() }
            }
    }

    private func feed() {
        guard let outcome = renders.outcome,
              renderWindow.show(outcome, fileName: fileURL?.lastPathComponent ?? Self.untitled, from: renders),
              placement == .window else { return }
        open()
    }

    private func open() {
        guard !renderWindow.isOpen else { return }
        renderWindow.opening(returningKeyTo: NSApp.keyWindow)
        openWindow(id: RenderWindowModel.windowID)
    }
}
