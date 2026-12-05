import SwiftUI

/// A document window's Render: the toolbar button and Model › Render (F6,
/// through `renderAction`) render the editor's current text, unsaved,
/// through the chosen OpenSCAD (`RenderModel`), the toolbar showing Stop
/// while it runs and a status line under the editor saying how it ended.
/// Without a ready OpenSCAD they show what to do about it (`OpenSCADSheet`).
/// The editor stays usable throughout.
struct RenderControls: ViewModifier {

    static let title = "Render"

    let document: SCADDocument
    let fileURL: URL?
    @Environment(OpenSCADLocator.self) private var locator
    @State private var renders = RenderModel()
    @State private var showsOpenSCAD = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if renders.isRunning {
                        Button("Stop", systemImage: "stop.circle") { renders.stop() }
                            .help("Stop rendering")
                    } else {
                        Button(Self.title, systemImage: "cube", action: render)
                            .help("Render (F6)")
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if renders.isRunning || renders.outcome != nil {
                    RenderStatusLine(outcome: renders.outcome, isRunning: renders.isRunning)
                }
            }
            .focusedSceneValue(\.renderAction, render)
            .sheet(isPresented: $showsOpenSCAD) {
                OpenSCADSheet(status: locator.status,
                              choose: { Task { await locator.choose() } },
                              tryAgain: { Task { await locator.refresh() } },
                              dismiss: { showsOpenSCAD = false })
            }
            .onChange(of: locator.status) {
                // Chosen from the sheet and ready: render what was asked for.
                if showsOpenSCAD, locator.status.isReady {
                    showsOpenSCAD = false
                    render()
                }
            }
    }

    private func render() {
        Task {
            await locator.refresh()
            guard locator.status.isReady, let install = locator.install else {
                showsOpenSCAD = true
                return
            }
            renders.start(document.text, document: fileURL, install: install)
        }
    }
}

extension FocusedValues {
    /// The front document window's Render, for Model › Render.
    @Entry var renderAction: (() -> Void)?
}
