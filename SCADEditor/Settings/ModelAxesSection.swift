import AppKit
import SwiftUI
import os

/// Settings' model view section: where renders show (as the editor
/// window's toolbar chooser does, the same setting), whether the axes (with
/// their ruler) and the grid are shown, and their colors, kept in the app's
/// key-value storage; Restore Defaults brings back the axes and grid, in white.
struct ModelAxesSection: View {

    @AppStorage(ModelAxesPreferences.storageKey) private var preferences = ModelAxesPreferences()
    @AppStorage(ModelViewPlacement.storageKey) private var placement = ModelViewPlacement.standard

    var body: some View {
        Section("Model View") {
            Picker("Renders show", selection: $placement) {
                ForEach(ModelViewPlacement.allCases) { place in
                    Text(place.title).tag(place)
                }
            }
            LabeledContent("Axes and ruler") {
                HStack {
                    Toggle("Show", isOn: $preferences.showsAxes).labelsHidden()
                    ColorPicker("Color", selection: color(\.axesColor), supportsOpacity: false).labelsHidden()
                }
            }
            LabeledContent("Grid") {
                HStack {
                    Toggle("Show", isOn: $preferences.showsGrid).labelsHidden()
                    ColorPicker("Color", selection: color(\.gridColor), supportsOpacity: false).labelsHidden()
                }
            }
            HStack {
                Text("The axes run through the model's origin; the grid lies on its X/Y plane.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Spacer()
                Button("Restore Defaults") { preferences = ModelAxesPreferences() }
                    .disabled(preferences.isDefault)
            }
        }
    }

    /// A color well's binding to one of the saved colors. A pick with no
    /// sRGB form keeps the color as it was, and says so in the log.
    private func color(_ keyPath: WritableKeyPath<ModelAxesPreferences, SRGBColor>) -> SwiftUI.Binding<CGColor> {
        SwiftUI.Binding {
            preferences[keyPath: keyPath].nsColor.cgColor
        } set: { picked in
            guard let color = NSColor(cgColor: picked).flatMap(SRGBColor.init) else {
                ModelAxesPreferences.logger.error("the picked model axes color has no sRGB form; keeping the last one")
                return
            }
            preferences[keyPath: keyPath] = color
        }
    }
}

#Preview("Defaults") {
    Form { ModelAxesSection() }
        .formStyle(.grouped)
        .defaultAppStorage(UserDefaults(suiteName: "preview.modelAxes.defaults") ?? .standard)
}

#Preview("Changed") {
    let defaults = UserDefaults(suiteName: "preview.modelAxes.changed") ?? .standard
    var changed = ModelAxesPreferences()
    changed.showsGrid = false
    changed.axesColor = SRGBColor(.systemYellow) ?? .white
    defaults.set(changed.rawValue, forKey: ModelAxesPreferences.storageKey)
    return Form { ModelAxesSection() }
        .formStyle(.grouped)
        .defaultAppStorage(defaults)
}
