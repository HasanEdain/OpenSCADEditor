import SwiftUI

/// The window of one open `.scad` file: its text, lexed and analysed after
/// each edit, off the main actor; each analysis names the live tokens. The
/// window opens where the file was last, or cascades (`EditorWindowFrames`).
struct SCADDocumentView: View {

    let document: SCADDocument
    @Environment(LibraryAccess.self) private var libraries
    @Environment(OpenSCADFeatureAccess.self) private var features
    @Environment(\.documentConfiguration) private var configuration
    @State private var analyzer: DocumentAnalyzer?
    @State private var tokenizer = LiveTokenizer()
    @State private var navigator = EditorNavigator()
    /// The window's renders, whose messages the editor marks on their lines.
    @State private var renders = RenderModel()
    /// The customizer's parameters, from the latest analysis (`customizer-panel`).
    @State private var parameters: [CustomizerParameter] = []
    @AppStorage(CustomizerPanel.shownStorageKey) private var showsCustomizer = false
    /// How the panel's controls write into the editor.
    @State private var customizer = CustomizerEditor()

    var body: some View {
        #if DEBUG
        editor.modifier(RelatedFileSpikeControls(document: document, fileURL: configuration?.fileURL))
        #else
        editor
        #endif
    }

    private var editor: some View {
        SourceTextView(document: document, markers: markerFeed, renderMarkers: renderMarkerFeed, tokens: tokenizer.latest,
                       tokensGeneration: tokenizer.generation, analysis: analyzer?.latest?.analysis,
                       analysisGeneration: analyzer?.generation ?? 0, navigator: navigator,
                       customizer: customizer)
            .toolbar {
                ToolbarItem(placement: .navigation) { SymbolMenuButton(navigator: navigator) }
            }
            .modifier(RenderControls(document: document, fileURL: configuration?.fileURL, renders: renders))
            .modifier(ModelExportControls(document: document, renders: renders))
            .modifier(BatchExportControls(document: document, fileURL: configuration?.fileURL))
            .inspector(isPresented: $showsCustomizer) {
                CustomizerPanel(parameters: parameters) { parameter, value, phase in
                    customizer.set(parameter.name, to: value, phase: phase)
                }
                    .inspectorColumnWidth(min: CustomizerPanel.minimumWidth, ideal: CustomizerPanel.idealWidth,
                                          max: CustomizerPanel.maximumWidth)
                    .toolbar {
                        Button(CustomizerPanel.title, systemImage: "slider.horizontal.3") { showsCustomizer.toggle() }
                            .help("Show or hide the customizer (⌃⌘I)")
                    }
            }
            .background(EditorWindowFrames(fileURL: configuration?.fileURL))
            .onChange(of: document.text, initial: true) { analyse() }
            .onChange(of: analyzer?.generation) {
                if let latest = analyzer?.latest {
                    tokenizer.analysed(latest.analysis)
                    parameters = CustomizerReader.parameters(in: latest.analysis.tree, keeping: parameters)
                }
            }
            .onChange(of: configuration?.fileURL) { analyse() }
            .onChange(of: libraries.grantsVersion) { analyse() }
            .onChange(of: libraries.contextVersion) {
                // The search changed (OpenSCAD chosen): a new analyzer reads through the new context.
                analyzer = nil
                analyse()
            }
            .onChange(of: features.status.followed) {
                // The features followed changed (OpenSCAD's preferences granted or forgotten).
                analyzer = nil
                analyse()
            }
    }

    /// The latest analysis's messages (an overwrite's with **Rename…**), a marker with a **Grant access…**
    /// button for each file it couldn't read, and the editor's notes, each
    /// shadowed variable's with **Rename…**.
    private var markerFeed: MarkerFeed {
        guard let analyzer, let latest = analyzer.latest else { return .none }
        let access = libraries
        let navigator = navigator
        let grants = latest.accessNeeds.map { need in
            LineMarker(location: need.location, kind: .warning, message: need.message,
                       action: MarkerAction(title: "Grant access…") { FolderGrantPanel.ask(for: need, through: access) })
        }
        let notes = latest.shadowMarkers { location in navigator.rename(location) }
        let messages = latest.documentMarkers { location in navigator.renameApart(location) }
        return MarkerFeed(generation: analyzer.generation, markers: messages + grants + notes,
                          settling: latest.settling)
    }

    /// The last finished render's messages, numbered by the text it rendered.
    private var renderMarkerFeed: RenderMarkerFeed {
        RenderMarkerFeed(generation: renders.finishedCount, messages: renders.messages, text: renders.renderedText)
    }

    /// Analyses the current text as the file it is (`unsaved` until saved,
    /// so its `use`s resolve from the search path only).
    private func analyse() {
        let analyzer = analyzer ?? DocumentAnalyzer(libraries: libraries.context, features: features.status.followed)
        self.analyzer = analyzer
        let file = configuration?.fileURL.map(SourceFileID.init) ?? .unsaved
        let source = SourceText(document.text, file: file)
        tokenizer.textChanged(source)
        analyzer.textChanged(source)
    }
}

#Preview {
    SCADDocumentView(document: SCADDocument(text: "sphere(r = 5);\n"))
        .environment(EditorAppearance())
        .environment(LibraryAccess())
        .environment(OpenSCADLocator(store: BookmarkStore(key: BookmarkStore.openSCADKey, defaults: UserDefaults(suiteName: "preview.document") ?? .standard)))
        .environment(OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: UserDefaults(suiteName: "preview.document") ?? .standard)))
        .frame(width: 600, height: 400)
}
