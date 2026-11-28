import SwiftUI

/// Settings' Colors tab: a Light and a Dark sample pinned at the top, so
/// a change to either well shows at once whatever the Mac's appearance,
/// and the wells scrolling under them.
struct ThemeColorsPane: View {

    private static let spacing: CGFloat = 12

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Self.spacing) {
                ForEach(ThemeAppearance.allCases, id: \.self) { appearance in
                    ThemeSampleView(appearance: appearance)
                }
            }
            .padding(Self.spacing)
            Divider()
            Form { ThemeColorsSection() }
                .formStyle(.grouped)
        }
    }
}

#Preview {
    ThemeColorsPane()
        .environment(EditorAppearance())
        .frame(width: 600, height: 640)
}
