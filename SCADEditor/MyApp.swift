import SwiftUI

@main struct MyApp: App {

    @State private var appearance = EditorAppearance()
    @State private var libraries = LibraryAccess()

    var body: some Scene {
        DocumentGroup { document in
            SCADDocumentView(document: document)
                .environment(appearance)
                .environment(libraries)
        } makeDocument: { _, _ in
            SCADDocument()
        }
        .commands {
            FindCommands()
            CompletionCommands()
            FoldCommands()
            NavigateCommands()
            RefactorCommands()
            #if DEBUG
            CommandMenu("Debug") {
                SpikesMenuButton()
                SampleMarkersMenuButton()
            }
            #endif
        }

        Settings {
            EditorSettingsView()
                .environment(appearance)
                .environment(libraries)
        }

        #if DEBUG
        Window("Spikes", id: SpikesView.windowID) {
            SpikesView()
        }
        #endif
    }
}
