#if DEBUG
import AppKit
import SwiftUI

/// A saved document window's Debug › Related File Spike: runs
/// `RelatedFileSpike` on its file with the OpenSCAD chosen, appends the
/// findings to `Application Support/Spike/RelatedFile.txt` in the app's
/// container, and shows them in an alert.
struct RelatedFileSpikeControls: ViewModifier {

    static let title = "Related File Spike"

    let document: SCADDocument
    let fileURL: URL?
    @Environment(OpenSCADLocator.self) private var locator
    @Environment(OpenSCADFeatureAccess.self) private var features

    func body(content: Content) -> some View {
        content
            .focusedSceneValue(\.relatedFileSpike, fileURL.map { url in RelatedFileSpikeAction { run(on: url) } })
    }

    private func run(on url: URL) {
        Task {
            await locator.refresh()
            guard let install = locator.install else {
                show(["Choose OpenSCAD first (Model › Render)."])
                return
            }
            let setup = RelatedFileSpike.Setup(document: url, text: document.text, executable: install.executableURL,
                                               searchPath: LibrarySearchPath(openscad: install.bundleURL),
                                               features: features.status.enabled)
            let lines = await RelatedFileSpike.run(setup)
            var report = SpikeReport(fileName: "RelatedFile.txt")
            lines.forEach { report.add($0) }
            show(lines)
        }
    }

    private func show(_ lines: [String]) {
        SpikeAlert.show(Self.title, lines)
    }
}

extension FocusedValues {
    /// The front saved document's related file spike, for the Debug menu.
    @Entry var relatedFileSpike: RelatedFileSpikeAction?
}
#endif
