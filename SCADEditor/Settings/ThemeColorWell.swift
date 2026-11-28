import AppKit
import SwiftUI

/// One slot's color in one appearance: a color well showing what the theme
/// uses there, saving what the user picks as an override, and a warning
/// with the ratio when the color is hard to read (it is used all the same).
struct ThemeColorWell: View {

    let slot: ColorSlot
    let appearance: ThemeAppearance
    @SwiftUI.Binding var overrides: ThemeOverrides

    private var theme: SyntaxTheme { SyntaxTheme(overrides: overrides) }

    private var selection: SwiftUI.Binding<CGColor> {
        SwiftUI.Binding {
            theme.srgb(for: slot, in: appearance)?.nsColor.cgColor ?? NSColor.textColor.cgColor
        } set: { picked in
            overrides[slot, appearance] = NSColor(cgColor: picked).flatMap(SRGBColor.init)
        }
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            ColorPicker(appearance.title, selection: selection, supportsOpacity: false)
            if let ratio = theme.contrast(for: slot, in: appearance), ratio < SyntaxTheme.minimumContrast {
                Label("\(ratio.formatted(.number.precision(.fractionLength(1)))):1, hard to read",
                      systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview("Standard") {
    @Previewable @State var overrides = ThemeOverrides()
    ThemeColorWell(slot: .comment, appearance: .light, overrides: $overrides)
        .padding()
}

#Preview("Hard to read") {
    @Previewable @State var overrides: ThemeOverrides = {
        var overrides = ThemeOverrides()
        overrides[.comment, .light] = SRGBColor(red: 0.9, green: 0.9, blue: 0.9)
        return overrides
    }()
    ThemeColorWell(slot: .comment, appearance: .light, overrides: $overrides)
        .padding()
}
