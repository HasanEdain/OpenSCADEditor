import SwiftUI

/// The small control in every editor window's toolbar that chooses where
/// renders show. One choice for the whole app, kept across launches, so
/// changing it in one window changes it in all.
struct PlacementChooser: View {

    @AppStorage(ModelViewPlacement.storageKey) private var placement = ModelViewPlacement.standard

    var body: some View {
        Picker("Render Location", selection: $placement) {
            ForEach(ModelViewPlacement.allCases) { place in
                Label(place.title, systemImage: place.systemImage).tag(place)
            }
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .help("Where renders show: beside the editor, below it, or in the Render window")
    }
}

#Preview {
    PlacementChooser()
        .padding()
        .defaultAppStorage(UserDefaults(suiteName: "preview.placement") ?? .standard)
}
