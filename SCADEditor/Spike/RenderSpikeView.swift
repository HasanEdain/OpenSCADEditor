#if DEBUG
import SwiftUI

/// The `spike-render-cli` window: connects the spike's model to its controls.
struct RenderSpikeView: View {
    @State private var model = RenderSpikeModel()

    var body: some View {
        RenderSpikeControls(
            lines: model.report.lines,
            openSCADPath: model.install?.bundleURL.path(percentEncoded: false),
            isBusy: model.isBusy,
            locate: { Task { await model.locate() } },
            renderFile: { Task { await model.renderFile() } },
            renderFolder: { Task { await model.renderFolder() } })
        .task { await model.restore() }
    }
}

#Preview {
    RenderSpikeView()
}
#endif
