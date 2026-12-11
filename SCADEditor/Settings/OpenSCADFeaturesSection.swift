import SwiftUI

/// Settings' experimental features: whether SCADEditor may read OpenSCAD's
/// own Preferences › Features, and which they turn on.
struct OpenSCADFeaturesSection: View {

    @Environment(OpenSCADFeatureAccess.self) private var access

    var body: some View {
        Section("OpenSCAD’s experimental features") {
            OpenSCADFeaturesContent(status: access.status,
                                    grant: { access.grant() },
                                    remove: { access.forget() })
        }
    }
}

#Preview {
    Form { OpenSCADFeaturesSection() }
        .formStyle(.grouped)
        .environment(OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey,
                                                                defaults: UserDefaults(suiteName: "preview.features") ?? .standard)))
}
