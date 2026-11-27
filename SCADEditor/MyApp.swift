import SwiftUI

@main struct MyApp: App {

    @State private var appearance = EditorAppearance()

    var body: some Scene {
        DocumentGroup { document in
            SCADDocumentView(document: document)
                .environment(appearance)
        } makeDocument: { _, _ in
            SCADDocument()
        }
        .commands {
            #if DEBUG
            CommandMenu("Debug") { SpikesMenuButton() }
            #endif
        }

        #if DEBUG
        Window("Spikes", id: SpikesView.windowID) {
            SpikesView()
        }
        #endif
    }
}
