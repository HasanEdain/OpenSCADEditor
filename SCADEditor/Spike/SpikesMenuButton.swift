#if DEBUG
import SwiftUI

/// The Debug menu's item that opens the spikes' window.
struct SpikesMenuButton: View {

    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Show Spikes") { openWindow(id: SpikesView.windowID) }
    }
}

#Preview {
    SpikesMenuButton()
}
#endif
