import SwiftUI

/// Settings' experimental-features row for a given status: what is known of
/// OpenSCAD's own feature choices, with Grant Access… or Remove.
struct OpenSCADFeaturesContent: View {

    let status: OpenSCADFeatureStatus
    let grant: () -> Void
    let remove: () -> Void

    var body: some View {
        LabeledContent("Experimental features") {
            if status == .notGranted {
                Button("Grant Access…", action: grant)
            } else {
                Button("Remove", action: remove)
            }
        }
        // One row per feature, so a list of nine stays readable.
        ForEach(status.enabled, id: \.self) { name in
            LabeledContent {
                if EditorFeatureSupport.isMarked(name) {
                    Text("not yet checked by the editor")
                        .foregroundStyle(.secondary)
                }
            } label: {
                Text(name)
                    .font(.body.monospaced())
                    .textSelection(.enabled)
            }
        }
        Text(status.message)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
    }
}

#Preview("Not granted") {
    Form { OpenSCADFeaturesContent(status: .notGranted, grant: {}, remove: {}) }
        .formStyle(.grouped)
}

#Preview("Read") {
    Form {
        // Followed, no effect on the editor, and not yet checked: only `lazy-union` is marked.
        OpenSCADFeaturesContent(status: .read(OpenSCADFeatures(enabled: ["import-function", "object-function",
                                                                         "predictible-output", "lazy-union"])),
                                grant: {}, remove: {})
    }
    .formStyle(.grouped)
}

#Preview("Read, none on") {
    Form { OpenSCADFeaturesContent(status: .read(OpenSCADFeatures(enabled: [])), grant: {}, remove: {}) }
        .formStyle(.grouped)
}

#Preview("Unreadable") {
    Form {
        OpenSCADFeaturesContent(status: .unreadable(reason: "The file couldn’t be opened."), grant: {}, remove: {})
    }
    .formStyle(.grouped)
}
