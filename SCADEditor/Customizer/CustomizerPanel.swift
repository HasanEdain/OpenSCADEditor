import SwiftUI

/// The customizer inspector beside the editor: a section per group
/// (`CustomizerGroup`), a row per parameter, or a note when the file has
/// none. A change doesn't render; Render (F6) does.
struct CustomizerPanel: View {

    let parameters: [CustomizerParameter]
    /// Called with a parameter, the value a control sets and the action's
    /// phase; `nil` while controls can't change the file.
    var change: ((CustomizerParameter, CustomizerParameter.Value, CustomizerPhase) -> Void)?

    var body: some View {
        if parameters.isEmpty {
            ContentUnavailableView("No Parameters", systemImage: "slider.horizontal.3",
                                   description: Text(Self.emptyHint))
        } else {
            Form {
                ForEach(CustomizerGroup.grouped(parameters)) { group in
                    Section(group.name ?? "") {
                        ForEach(group.parameters, id: \.name) { parameter in
                            CustomizerRow(parameter: parameter, change: change.map { change in { change(parameter, $0, $1) } })
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
    }

    static let title = "Customizer"
    /// Whether the panel is shown, kept across launches.
    static let shownStorageKey = "editor.customizerShown.v1"
    static let minimumWidth: CGFloat = 220
    static let idealWidth: CGFloat = 280
    static let maximumWidth: CGFloat = 420

    static let emptyHint = "Assign a number, string, true or false, or a list of numbers at the top of the file, "
        + "before any { — for example width = 10; // [0:5:50]"
}

#Preview("Parameters") {
    CustomizerPanel(parameters: CustomizerPreviewData.parameters, change: { _, _, _ in })
        .frame(width: 300, height: 700)
}

#Preview("Read only") {
    CustomizerPanel(parameters: CustomizerPreviewData.parameters)
        .frame(width: 300, height: 700)
}

#Preview("None") {
    CustomizerPanel(parameters: [])
        .frame(width: 300, height: 400)
}
