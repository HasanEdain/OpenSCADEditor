import SwiftUI

/// A short model in the editor's own view, colored with the theme as it is
/// chosen: every style appears, and clicking a bracket shows the pair. It
/// can't be edited, so its colors always match its text.
struct ThemeSampleView: View {

    static let text = """
        // Every style, in the theme's colors
        $fn = 48;
        label = "lid";
        function half(x) = x / 2;
        module box(size) cube([size, half(size), 10]);
        if (true) box(20);
        oops = 1 @ 2;

        """

    private static let height: CGFloat = 140

    @State private var document = SCADDocument(text: Self.text)
    private static let tokens = LiveTokens(SourceText(Self.text)).named(by: DocumentAnalysis(Self.text))

    var body: some View {
        SourceTextView(document: document, tokens: Self.tokens, tokensGeneration: 1, isEditable: false)
            .frame(height: Self.height)
    }
}

#Preview("Light") {
    ThemeSampleView()
        .environment(EditorAppearance())
        .frame(width: 480)
}

#Preview("Dark") {
    ThemeSampleView()
        .environment(EditorAppearance())
        .preferredColorScheme(.dark)
        .frame(width: 480)
}
