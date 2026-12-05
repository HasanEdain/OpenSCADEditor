import MeshViewKit
import SwiftUI

/// The model beside the editor: the last render's mesh in MeshViewKit's
/// view. Once a later render fails, is empty or is stopped, the mesh stays,
/// dimmed and marked out of date, so the last good model is still there to
/// look at. The axes and grid follow Settings › Editor › Model View; a
/// trackpad pinch zooms, beside the zoom buttons, and a two-finger drag
/// slides the view.
struct ModelPane: View {

    let mesh: MeshV1
    let isCurrent: Bool
    /// Told when a new mesh is first on screen.
    var onShown: () -> Void = {}

    @AppStorage(ModelAxesPreferences.storageKey) private var axes = ModelAxesPreferences()

    static let minimumWidth: CGFloat = 240
    private static let outOfDateOpacity = 0.5
    private static let padding: CGFloat = 8

    var body: some View {
        MeshViewV1(mesh: mesh, axesStyle: axes.style, allowsPinchZoom: true, allowsPan: true, onShown: { _ in onShown() })
            .opacity(isCurrent ? 1 : Self.outOfDateOpacity)
            .overlay(alignment: .topLeading) {
                if !isCurrent {
                    Label("Out of date", systemImage: "clock.arrow.circlepath")
                        .font(.callout)
                        .padding(.horizontal, Self.padding)
                        .padding(.vertical, Self.padding / 2)
                        .background(.regularMaterial, in: Capsule())
                        .padding(Self.padding)
                        .help("The last render didn't make a model; this is the one before it")
                }
            }
            .frame(minWidth: Self.minimumWidth)
    }
}

#Preview("Current") {
    ModelPane(mesh: ModelPanePreview.box, isCurrent: true).frame(width: 400, height: 320)
}

#Preview("Out of date") {
    ModelPane(mesh: ModelPanePreview.box, isCurrent: false).frame(width: 400, height: 320)
}
