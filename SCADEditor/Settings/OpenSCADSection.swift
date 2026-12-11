import SwiftUI

/// Settings' OpenSCAD: the app chosen for rendering and whether it's ready,
/// with Change… to choose another.
struct OpenSCADSection: View {

    @Environment(OpenSCADLocator.self) private var locator

    var body: some View {
        Section("OpenSCAD") {
            LabeledContent("Renders with") {
                HStack {
                    Text(locator.install?.bundleURL.lastPathComponent ?? "Not chosen")
                        .help(locator.install?.bundleURL.path(percentEncoded: false) ?? "")
                        .textSelection(.enabled)
                    Button(locator.install == nil ? "Choose…" : "Change…") {
                        Task { await locator.choose() }
                    }
                }
            }
            Text(locator.status.message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        .task { await locator.refresh() }
    }
}

#Preview("None chosen") {
    Form { OpenSCADSection() }
        .formStyle(.grouped)
        .environment(OpenSCADLocator(store: BookmarkStore(key: BookmarkStore.openSCADKey, defaults: UserDefaults(suiteName: "preview.openscad") ?? .standard)))
}
