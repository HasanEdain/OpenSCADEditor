import SwiftUI

/// The window of one open `.scad` file: its text, analysed after each edit.
struct SCADDocumentView: View {

    let document: SCADDocument
    @Environment(LibraryAccess.self) private var libraries
    @Environment(\.documentConfiguration) private var configuration
    @State private var analyzer: DocumentAnalyzer?

    var body: some View {
        SourceTextView(document: document, markers: markerFeed)
            .onChange(of: document.text, initial: true) { analyse() }
            .onChange(of: configuration?.fileURL) { analyse() }
            .onChange(of: libraries.grantsVersion) { analyse() }
    }

    /// The latest analysis's messages, and a marker with a **Grant access…**
    /// button for each file it couldn't read.
    private var markerFeed: MarkerFeed {
        guard let analyzer, let latest = analyzer.latest else { return .none }
        let access = libraries
        let grants = latest.accessNeeds.map { need in
            LineMarker(location: need.location, kind: .warning, message: need.message,
                       action: MarkerAction(title: "Grant access…") { FolderGrantPanel.ask(for: need, through: access) })
        }
        return MarkerFeed(generation: analyzer.generation, markers: latest.documentMarkers + grants,
                          settling: latest.settling)
    }

    /// Analyses the current text as the file it is (`unsaved` until saved,
    /// so its `use`s resolve from the search path only).
    private func analyse() {
        let analyzer = analyzer ?? DocumentAnalyzer(libraries: libraries.context)
        self.analyzer = analyzer
        let file = configuration?.fileURL.map(SourceFileID.init) ?? .unsaved
        analyzer.textChanged(SourceText(document.text, file: file))
    }
}

#Preview {
    SCADDocumentView(document: SCADDocument(text: "sphere(r = 5);\n"))
        .environment(EditorAppearance())
        .environment(LibraryAccess())
        .frame(width: 600, height: 400)
}
