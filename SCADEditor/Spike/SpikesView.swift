#if DEBUG
import SwiftUI

/// The spikes' window, in Debug builds only: one tab per spike. The
/// harnesses behind `Spikes/EditorNative.md` and the render spike.
struct SpikesView: View {

    static let windowID = "spikes"

    var body: some View {
        TabView {
            Tab("Editor spike", systemImage: "text.cursor") { EditorSpikeView() }
            Tab("Render spike", systemImage: "cube") { RenderSpikeView() }
        }
    }
}

#Preview {
    SpikesView()
}
#endif
