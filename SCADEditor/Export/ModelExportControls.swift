import SwiftUI

/// A document window's Export STL (Model menu, through `exportModelAction`):
/// the action for the window's model, and a status line under the editor
/// while it runs and until its outcome is dismissed.
struct ModelExportControls: ViewModifier {

    let document: SCADDocument
    /// The window's renders, whose sheet shows what to do when OpenSCAD isn't ready.
    let renders: RenderModel
    @State private var exports = ModelExportModel()
    @State private var window = WindowReference()
    @Environment(OpenSCADLocator.self) private var locator
    @Environment(OpenSCADFeatureAccess.self) private var features

    func body(content: Content) -> some View {
        content
            .background(WindowReader(reference: window))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if exports.isRunning || exports.outcome != nil {
                    ModelExportStatusLine(outcome: exports.outcome, isRunning: exports.isRunning,
                                          stop: { exports.stop() }, dismiss: { exports.dismiss() })
                }
            }
            .focusedSceneValue(\.exportModelAction,
                               ExportModelAction(document: document, window: window, locator: locator, renders: renders,
                                                 features: features, exports: exports))
    }
}

extension FocusedValues {
    /// The front document window's Export STL, for the Model menu.
    @Entry var exportModelAction: ExportModelAction?
}
