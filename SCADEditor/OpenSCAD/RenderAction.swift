import Foundation

/// One window's Render, for the toolbar and Model › Render: renders the
/// document's current text through the chosen OpenSCAD, or, without a
/// ready one, asks the window to show what to do about it. The
/// experimental features OpenSCAD's preferences turn on are enabled.
///
/// A struct of what it acts on rather than a closure, so SwiftUI can
/// compare it as a focused value: the classes by identity, the URL by value.
struct RenderAction {

    let document: SCADDocument
    let fileURL: URL?
    let locator: OpenSCADLocator
    let renders: RenderModel
    let features: OpenSCADFeatureAccess

    func callAsFunction() {
        Task {
            await locator.refresh()
            guard locator.status.isReady, let install = locator.install else {
                renders.needsOpenSCAD = true
                return
            }
            renders.start(document.text, document: fileURL, install: install, features: features.status.enabled)
        }
    }
}
