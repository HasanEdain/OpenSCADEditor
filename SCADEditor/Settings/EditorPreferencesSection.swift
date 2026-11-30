import SwiftUI

/// Settings' editor preferences: line numbers, the tab width and whether Tab
/// inserts spaces, the column
/// guide's column and how much the letters past it are dimmed.
struct EditorPreferencesSection: View {

    @AppStorage(ColumnGuide.storageKey) private var guideColumn = ColumnGuide.defaultColumn
    @AppStorage(ColumnGuide.dimStorageKey) private var guideDim = ColumnGuide.defaultDim
    @AppStorage(LineNumbers.storageKey) private var showsLineNumbers = LineNumbers.shownByDefault
    @AppStorage(TabStops.storageKey) private var tabWidth = TabStops.defaultWidth
    @AppStorage(TabStops.spacesStorageKey) private var tabInsertsSpaces = TabStops.insertsSpacesByDefault

    var body: some View {
        Section("Editor") {
            Toggle("Line numbers", isOn: $showsLineNumbers)
            Picker("Tab width", selection: $tabWidth) {
                ForEach(TabStops.widths, id: \.self) { width in
                    Text(width == 1 ? "1 column" : "\(width) columns").tag(width)
                }
            }
            Toggle("Tab key inserts spaces", isOn: $tabInsertsSpaces)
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
    }
}

#Preview {
    Form { EditorPreferencesSection() }
        .formStyle(.grouped)
}
