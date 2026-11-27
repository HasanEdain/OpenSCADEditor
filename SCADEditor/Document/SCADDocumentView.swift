import SwiftUI

/// The window of one open `.scad` file.
struct SCADDocumentView: View {

    let document: SCADDocument

    var body: some View {
        SourceTextView(document: document)
    }
}

#Preview {
    SCADDocumentView(document: SCADDocument(text: "sphere(r = 5);\n"))
        .environment(EditorAppearance())
        .frame(width: 600, height: 400)
}
