import SwiftUI

/// A document window's Render: the toolbar button and Model › Render (F6,
/// through `renderAction`) render the editor's current text, unsaved,
/// through the chosen OpenSCAD (`RenderModel`), the toolbar showing Stop
/// while it runs, a status line under the editor saying how it ended, and
/// the last mesh made beside or below the editor (`ModelPane`, in a
/// `ModelSplit`) or in the shared Render window (`RenderWindowFeed`), as
/// the toolbar's `PlacementChooser` says.
/// Without a ready OpenSCAD they show what to do about it (`OpenSCADSheet`).
/// A render that needed an experimental feature SCADEditor may not read
/// asks for OpenSCAD's preferences once (`OpenSCADFeaturesSheet`), and
/// its status line says so until they are read. One that couldn't read a
/// file offers **Grant access…** on its status line (`FolderGrantPanel`),
/// and renders again once a folder is granted.
/// The editor stays usable throughout.
struct RenderControls: ViewModifier {

    static let title = "Render"

    let document: SCADDocument
    let fileURL: URL?
    /// The window's renders, owned by the window so the editor can mark their messages.
    @Bindable var renders: RenderModel
    @Environment(OpenSCADLocator.self) private var locator
    @Environment(OpenSCADFeatureAccess.self) private var features
    @Environment(LibraryAccess.self) private var libraries
    @State private var asksForFeatures = false
    @AppStorage(ModelViewPlacement.storageKey) private var placement = ModelViewPlacement.standard

    func body(content: Content) -> some View {
        // No axis: the model shows in the Render window, the editor alone here.
        ModelSplit(axis: placement.axis ?? .horizontal, model: placement.axis.flatMap { _ in modelPane }) {
            content
                .background(alignment: .bottomTrailing) {
                    // Until the first model arrives, so RealityKit is ready for it.
                    if renders.mesh == nil { ModelViewWarmup() }
                }
        }
            .toolbar {
                ToolbarItem(placement: .automatic) { PlacementChooser() }
                ToolbarItem(placement: .primaryAction) {
                    if renders.isRunning {
                        Button("Stop", systemImage: "stop.circle") { renders.stop() }
                            .help("Stop rendering")
                    } else {
                        Button(Self.title, systemImage: "cube") { render() }
                            .help("Render (F6)")
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if renders.isRunning || renders.outcome != nil {
                    RenderStatusLine(outcome: renders.outcome, isRunning: renders.isRunning, shownAfter: renders.shownAfter,
                                     messages: renders.messages,
                                     featuresNotRead: !renders.notEnabled.isEmpty && !features.status.isRead,
                                     unreadFiles: renders.unreadFiles, grantAccess: grantAccess)
                }
            }
            .modifier(RenderWindowFeed(renders: renders, fileURL: fileURL))
            .focusedSceneValue(\.renderAction, render)
            .sheet(isPresented: $renders.needsOpenSCAD) {
                OpenSCADSheet(status: locator.status,
                              choose: { Task { await locator.choose() } },
                              tryAgain: { Task { await locator.refresh() } },
                              dismiss: { renders.needsOpenSCAD = false })
            }
            .sheet(isPresented: $asksForFeatures) {
                OpenSCADFeaturesSheet(builtins: renders.notEnabled,
                                      grant: {
                                          asksForFeatures = false
                                          if features.grant() { render() }
                                      },
                                      notNow: {
                                          asksForFeatures = false
                                          features.decline()
                                      })
            }
            .onChange(of: renders.finishedCount) {
                if !renders.notEnabled.isEmpty, features.shouldAsk { asksForFeatures = true }
            }
            .onChange(of: libraries.grantsVersion) {
                // A folder granted may hold what the last render couldn't read.
                if !renders.unreadFiles.isEmpty, !renders.isRunning { render() }
            }
            .onChange(of: locator.status) {
                // Chosen from the sheet and ready: render what was asked for.
                if renders.needsOpenSCAD, locator.status.isReady {
                    renders.needsOpenSCAD = false
                    render()
                }
            }
    }

    /// The last render's model, once there is one.
    private var modelPane: ModelPane? {
        renders.mesh.map { ModelPane(mesh: $0, isCurrent: renders.meshIsCurrent, onShown: { renders.meshShown() }) }
    }

    /// Asks for the first file the last render couldn't read.
    private func grantAccess() {
        guard let unread = renders.unreadFiles.first else { return }
        FolderGrantPanel.ask(for: unread, through: libraries)
    }

    private var render: RenderAction {
        RenderAction(document: document, fileURL: fileURL, locator: locator, renders: renders, features: features)
    }
}

extension FocusedValues {
    /// The front document window's Render, for Model › Render.
    @Entry var renderAction: RenderAction?
}
