import SwiftUI

/// A short model in the editor's own view, in one appearance whatever the
/// Mac's, colored with the theme as it is chosen: every style appears, and
/// clicking a bracket shows the pair. It can't be edited, so its colors
/// always match its text.
struct ThemeSampleView: View {

    /// Short lines, so two samples fit side by side without wrapping.
    static let text = """
        // Every style
        $fn = 48;
        label = "lid";
        function half(x) = x / 2;
        module box(s) cube(s);
        if (true) box(half(20));
        oops = 1 @ 2;

        """

    private static let height: CGFloat = 140
    private static let tokens = LiveTokens(SourceText(Self.text)).named(by: DocumentAnalysis(Self.text))

    let appearance: ThemeAppearance
    @State private var document = SCADDocument(text: Self.text)

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(appearance.title)
                .font(.caption)
                .foregroundStyle(.secondary)
            SourceTextView(document: document, tokens: Self.tokens, tokensGeneration: 1, isEditable: false,
                           fixedAppearance: appearance)
                .frame(height: Self.height)
        }
    }
}

#Preview("Light") {
    ThemeSampleView(appearance: .light)
        .environment(EditorAppearance())
        .frame(width: 280)
        .padding()
}

#Preview("Dark, in a light window") {
    ThemeSampleView(appearance: .dark)
        .environment(EditorAppearance())
        .frame(width: 280)
        .padding()
}
