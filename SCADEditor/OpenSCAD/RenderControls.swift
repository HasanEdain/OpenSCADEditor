import SwiftUI

/// A document window's Render: the toolbar button and Model › Render (F6,
/// through `renderAction`) check the chosen OpenSCAD and show what to do
/// about it (`OpenSCADSheet`); the editor stays usable whatever it says.
struct RenderControls: ViewModifier {

    static let title = "Render"

    @Environment(OpenSCADLocator.self) private var locator
    @State private var showsOpenSCAD = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(Self.title, systemImage: "cube", action: render)
                        .help("Render (F6)")
                }
            }
            .focusedSceneValue(\.renderAction, render)
            .sheet(isPresented: $showsOpenSCAD) {
                OpenSCADSheet(status: locator.status,
                              choose: { Task { await locator.choose() } },
                              tryAgain: { Task { await locator.refresh() } },
                              dismiss: { showsOpenSCAD = false })
            }
    }

    private func render() {
        Task {
            await locator.refresh()
            showsOpenSCAD = true
        }
    }
}

extension FocusedValues {
    /// The front document window's Render, for Model › Render.
    @Entry var renderAction: (() -> Void)?
}
