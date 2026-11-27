import SwiftUI

/// The app's Settings: the editor's preferences, kept in the app's
/// key-value storage, never in a `.scad` file.
struct EditorSettingsView: View {

    @AppStorage(ColumnGuide.storageKey) private var guideColumn = ColumnGuide.defaultColumn

    var body: some View {
        Form {
            Stepper(value: $guideColumn, in: ColumnGuide.columns) {
                LabeledContent("Column guide", value: "\(guideColumn)")
            }
            Text("Code past the guide is dimmed. Lines wrap at the window's edge; nothing is changed to fit.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        .formStyle(.grouped)
        .frame(width: 420)
    }
}

#Preview {
    EditorSettingsView()
}
