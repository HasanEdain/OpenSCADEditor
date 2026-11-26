import SwiftUI

/// The spikes' window until the editor exists: one tab per spike.
struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Editor spike", systemImage: "text.cursor") { EditorSpikeView() }
            Tab("Render spike", systemImage: "cube") { RenderSpikeView() }
        }
    }
}

#Preview {
    ContentView()
}
