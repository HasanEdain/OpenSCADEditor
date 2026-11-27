#if DEBUG
import SwiftUI

/// The Debug menu's item that shows sample markers in every open editor.
struct SampleMarkersMenuButton: View {
    var body: some View {
        Button("Show Sample Markers") {
            NotificationCenter.default.post(name: SampleMarkers.notification, object: nil)
        }
    }
}

#Preview {
    SampleMarkersMenuButton()
}
#endif
