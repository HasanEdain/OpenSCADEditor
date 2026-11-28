import SwiftUI

/// Settings' colors: a Light and a Dark well for each theme color, saved
/// over the standard theme in the app's key-value storage; Restore Defaults
/// clears every choice. A sample below shows them on a model.
struct ThemeColorsSection: View {

    @AppStorage(ThemeOverrides.storageKey) private var overrides = ThemeOverrides()

    var body: some View {
        Section("Colors") {
            ForEach(ColorSlot.allCases, id: \.self) { slot in
                LabeledContent(slot.title) {
                    HStack(alignment: .top) {
                        ForEach(ThemeAppearance.allCases, id: \.self) { appearance in
                            ThemeColorWell(slot: slot, appearance: appearance, overrides: $overrides)
                        }
                    }
                }
            }
            HStack {
                Text("Errors stay underlined in any color. Click a bracket in the sample to see its pair.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Spacer()
                Button("Restore Defaults") { overrides = ThemeOverrides() }
                    .disabled(overrides.isEmpty)
            }
            ThemeSampleView()
        }
    }
}

#Preview {
    Form { ThemeColorsSection() }
        .formStyle(.grouped)
        .environment(EditorAppearance())
        .frame(width: 560, height: 700)
}
