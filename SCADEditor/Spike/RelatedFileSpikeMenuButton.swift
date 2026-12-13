#if DEBUG
import SwiftUI

/// The Debug menu's Related File Spike, for the front saved document;
/// gray when none is in front.
struct RelatedFileSpikeMenuButton: View {

    @FocusedValue(\.relatedFileSpike) private var spike

    var body: some View {
        Button(RelatedFileSpikeControls.title) { spike?.run() }
            .disabled(spike == nil)
    }
}

#Preview {
    RelatedFileSpikeMenuButton()
}
#endif
