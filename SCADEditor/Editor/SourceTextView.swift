import AppKit
import SwiftUI

/// A document's text in a native TextKit 2 text view: plain text, styled by
/// the environment's `EditorAppearance` and colored from its live tokens in the
/// theme chosen in Settings, soft-wrapped at the view's edge,
/// with the column guide from Settings and the standard find bar, undoing through the document's
/// undo manager (`SourceTextCoordinator`).
struct SourceTextView: NSViewRepresentable {

    let document: SCADDocument
    var markers: MarkerFeed = .none
    /// The last render's messages, shown on their lines.
    var renderMarkers: RenderMarkerFeed = .none
    /// The live tokens to color with, and which update they came from.
    var tokens: LiveTokens?
    var tokensGeneration = 0
    /// The latest analysis, for completion's names in scope and the file's definitions.
    var analysis: DocumentAnalysis?
    var analysisGeneration = 0
    /// The window's symbol menu, kept current by the editor.
    var navigator: EditorNavigator?
    /// How the customizer panel's controls write into this editor.
    var customizer: CustomizerEditor?
    /// Whether the text can be typed into; a read-only view still selects,
    /// so a click shows the bracket pair.
    var isEditable = true
    /// Light or dark whatever the window's appearance, as Settings' samples
    /// show each; `nil` follows the window.
    var fixedAppearance: ThemeAppearance?
    @Environment(EditorAppearance.self) private var appearance
    @AppStorage(ColumnGuide.storageKey) private var guideColumn = ColumnGuide.defaultColumn
    @AppStorage(ColumnGuide.dimStorageKey) private var guideDim = ColumnGuide.defaultDim
    @AppStorage(ThemeOverrides.storageKey) private var themeOverrides = ThemeOverrides()
    @AppStorage(TabStops.storageKey) private var tabWidth = TabStops.defaultWidth
    @AppStorage(TabStops.spacesStorageKey) private var tabInsertsSpaces = TabStops.insertsSpacesByDefault
    @AppStorage(LineNumbers.storageKey) private var showsLineNumbers = LineNumbers.shownByDefault

    func makeCoordinator() -> SourceTextCoordinator {
        SourceTextCoordinator(document: document)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let (scrollView, textView) = Self.makeEditor(isEditable: isEditable)
        scrollView.appearance = fixedAppearance.flatMap { NSAppearance(named: $0.name) }
        context.coordinator.attach(textView)
        if let navigator { context.coordinator.attachNavigator(navigator) }
        if let customizer { context.coordinator.attachCustomizer(customizer) }
        return scrollView
    }

    /// The text view in its scroll view: plain text, no automatic
    /// substitutions, undoing, and searched with the standard find bar
    /// (⌘F, ⌘G, ⌘E, Find and Replace), shown above the text, matches
    /// highlighted as you type, through a finder of our own that reaches
    /// folded lines (`SourceNSTextView.finder`); the gutter (`EditorGutter`)
    /// beside it. A replace goes through the text view, so
    /// it reaches the document and undoes as one step.
    static func makeEditor(isEditable: Bool = true) -> (NSScrollView, SourceNSTextView) {
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isEditable = isEditable
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.findBarPosition = .aboveContent
        scrollView.documentView = textView
        textView.attachFinder(to: scrollView)
        let gutter = EditorGutter(scrollView: scrollView, orientation: .verticalRuler)
        gutter.clientView = textView
        gutter.size(for: EditorStyle.standard.font, numbersWidth: 0)
        scrollView.verticalRulerView = gutter
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
        return (scrollView, textView)
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.undoManager = context.environment.undoManager
        context.coordinator.update(revision: document.revision, style: appearance.style,
                                   theme: SyntaxTheme(overrides: themeOverrides), guideColumn: guideColumn,
                                   guideDim: guideDim, showsLineNumbers: showsLineNumbers,
                                   tabWidth: tabWidth, tabInsertsSpaces: tabInsertsSpaces)
        context.coordinator.show(markers)
        context.coordinator.show(renderMarkers)
        context.coordinator.show(analysis, generation: analysisGeneration)
        context.coordinator.show(tokens, generation: tokensGeneration)
    }
}

private let previewModel = "// A box\nsize = 10;\nmodule box(s) cube(s);\nbox(size);\nlabel = \"lid\"; x = 1 @ 2;\n"
    + "translate([size, 0, 0]) box(size / 2); // a line running past the column guide, dimmed from column 80 on\n"

#Preview("A model, colored") {
    SourceTextView(document: SCADDocument(text: previewModel),
                   tokens: LiveTokens(SourceText(previewModel)).named(by: DocumentAnalysis(previewModel)),
                   tokensGeneration: 1)
        .environment(EditorAppearance())
        .frame(width: 480, height: 320)
}

#Preview("A model, dark") {
    SourceTextView(document: SCADDocument(text: previewModel),
                   tokens: LiveTokens(SourceText(previewModel)).named(by: DocumentAnalysis(previewModel)),
                   tokensGeneration: 1)
        .environment(EditorAppearance())
        .preferredColorScheme(.dark)
        .frame(width: 480, height: 320)
}

#Preview("Empty") {
    SourceTextView(document: SCADDocument())
        .environment(EditorAppearance())
        .frame(width: 480, height: 320)
}

#Preview("Large italic serif style") {
    SourceTextView(document: SCADDocument(text: "cube(10);\n"))
        .environment(EditorAppearance(style: EditorStyle(
            family: "Times New Roman", size: 24, weight: .bold, isItalic: true,
            textColor: .systemBlue, backgroundColor: .windowBackgroundColor, insertionPointColor: .systemRed)))
        .frame(width: 480, height: 320)
}
