import SwiftUI

/// Settings' editor preferences: line numbers, the column guide's column
/// and how much the letters past it are dimmed.
struct EditorPreferencesSection: View {

    @AppStorage(ColumnGuide.storageKey) private var guideColumn = ColumnGuide.defaultColumn
    @AppStorage(ColumnGuide.dimStorageKey) private var guideDim = ColumnGuide.defaultDim
    @AppStorage(LineNumbers.storageKey) private var showsLineNumbers = LineNumbers.shownByDefault

    var body: some View {
        Section("Editor") {
            Toggle("Line numbers", isOn: $showsLineNumbers)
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
