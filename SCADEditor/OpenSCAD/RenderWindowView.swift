import MeshViewKit
import SwiftUI

/// The shared Render window's content: the last render of any file,
/// titled with the file, with the editor's status line under it saying how
/// the render ended. One that failed or was empty leaves the model view
/// empty, but there, so the next model keeps the view's angle and zoom. It
/// keeps its size and place across launches, and closes itself when
/// renders stop showing in it.
struct RenderWindowView: View {

    @Environment(RenderWindowModel.self) private var renderWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @AppStorage(ModelViewPlacement.storageKey) private var placement = ModelViewPlacement.standard
    @AppStorage(ModelAxesPreferences.storageKey) private var axes = ModelAxesPreferences()

    var body: some View {
        content
            .navigationTitle(renderWindow.windowTitle)
            .onAppear { renderWindow.opened() }
            .onDisappear { renderWindow.closed() }
            .background(WindowFrameAutosave(name: RenderWindowModel.frameName))
            .onChange(of: placement) {
                if placement != .window { dismissWindow(id: RenderWindowModel.windowID) }
            }
    }

    @ViewBuilder private var content: some View {
        if let shown = renderWindow.shown {
            MeshViewV1(mesh: shown.mesh ?? MeshV1(), axesStyle: axes.style, allowsPinchZoom: true, allowsPan: true,
                       onShown: { _ in renderWindow.meshShown() })
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    RenderStatusLine(outcome: shown.outcome, isRunning: false)
                }
        } else {
            ContentUnavailableView("No Render Yet", systemImage: "cube",
                                   description: Text("Render a file (F6) to see its model here."))
        }
    }
}

#Preview("No render yet") {
    RenderWindowView()
        .environment(RenderWindowModel())
        .frame(width: 480, height: 360)
}

#Preview("Rendered") {
    let model = RenderWindowModel()
    model.show(.rendered(mesh: ModelPanePreview.box, duration: .milliseconds(200)), fileName: "Box.scad")
    return RenderWindowView()
        .environment(model)
        .frame(width: 480, height: 360)
}

#Preview("Failed") {
    let model = RenderWindowModel()
    model.show(.failed(reason: "ERROR: Parser error in file \"Box.scad\", line 3: syntax error"), fileName: "Box.scad")
    return RenderWindowView()
        .environment(model)
        .frame(width: 480, height: 360)
}

#Preview("Empty") {
    let model = RenderWindowModel()
    model.show(.empty(duration: .milliseconds(80)), fileName: "Box.scad")
    return RenderWindowView()
        .environment(model)
        .frame(width: 480, height: 360)
}
