#if DEBUG
import SwiftUI

/// The editor spike's window: open a file, see it colored, put the caret by
/// a bracket, fold regions from the list, type, and report the timings.
struct EditorSpikeView: View {

    @State private var model = EditorSpikeModel()

    var body: some View {
        HSplitView {
            EditorSpikeTextView(model: model)
                .frame(minWidth: 420, minHeight: 360)
            EditorSpikeSidebar(model: model)
                .frame(minWidth: 220, idealWidth: 280)
        }
    }
}

#Preview {
    EditorSpikeView()
        .frame(width: 800, height: 500)
}
#endif
