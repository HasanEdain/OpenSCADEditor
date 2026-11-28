import SwiftUI

/// The app's Settings: the editor's preferences, kept in the app's
/// key-value storage, never in a `.scad` file: the column guide, the theme's
/// colors, and the folders it may read.
struct EditorSettingsView: View {

    @AppStorage(ColumnGuide.storageKey) private var guideColumn = ColumnGuide.defaultColumn
    @AppStorage(ColumnGuide.dimStorageKey) private var guideDim = ColumnGuide.defaultDim

    private static let width: CGFloat = 560

    var body: some View {
        Form {
            Section("Editor") {
                Stepper(value: $guideColumn, in: ColumnGuide.columns) {
                    LabeledContent("Column guide", value: "\(guideColumn)")
                }
                Slider(value: $guideDim, in: ColumnGuide.dims, step: ColumnGuide.dimStep) {
                    LabeledContent("Past the guide", value: guideDim.formatted(.percent.precision(.fractionLength(0))))
                }
                Text("Letters past the guide are dimmed (100% leaves them as they are). Lines wrap at the window's edge; nothing is changed to fit.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            ThemeColorsSection()
            GrantedFoldersSection()
        }
        .formStyle(.grouped)
        .frame(width: Self.width)
    }
}

#Preview {
    EditorSettingsView()
        .environment(EditorAppearance())
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.settings") ?? .standard)))
}
