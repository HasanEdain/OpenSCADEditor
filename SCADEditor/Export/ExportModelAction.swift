import Foundation

/// One window's Export STL, for Model › Export STL: checks OpenSCAD (or asks
/// the window to show what to do about it, as Render does), saves the
/// document, a new one through the save panel, so the STL is made from
/// exactly the saved file, then renders it to the file remembered for the
/// model, or, the first time and once that file has gone, to one chosen in
/// a save panel (`ExportPanel`).
///
/// A struct of what it acts on rather than a closure, so SwiftUI can
/// compare it as a focused value: the classes by identity.
struct ExportModelAction {

    static let title = "Export STL"

    let document: SCADDocument
    let window: WindowReference
    let locator: OpenSCADLocator
    let renders: RenderModel
    let features: OpenSCADFeatureAccess
    let exports: ModelExportModel
    var store = ExportedFileStore()

    func callAsFunction() {
        Task {
            await locator.refresh()
            guard locator.status.isReady, let install = locator.install else {
                renders.needsOpenSCAD = true
                return
            }
            guard let model = await DocumentSaver.save(window.window),
                  let destination = await destination(for: model) else { return }
            let request = ModelExportJob.Request(text: document.text, document: model, executable: install.executableURL,
                                                 searchPath: LibrarySearchPath(openscad: install.bundleURL),
                                                 features: features.status.enabled)
            exports.start(request, to: destination, model: model, store: store)
        }
    }

    /// The remembered file while it is still where it was chosen, else one
    /// chosen now; `nil` if the panel was cancelled.
    private func destination(for model: URL) async -> ModelExportModel.Destination? {
        if let remembered = store.file(for: model)?.destination() {
            return ModelExportModel.Destination(url: remembered, isScoped: true)
        }
        guard let chosen = await ExportPanel.chooseSTL(for: model, in: window.window) else { return nil }
        return ModelExportModel.Destination(url: chosen, isScoped: false)
    }
}
