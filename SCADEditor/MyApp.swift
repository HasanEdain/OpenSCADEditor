import SwiftUI

@main struct MyApp: App {

    @State private var appearance = EditorAppearance()
    @State private var libraries: LibraryAccess
    @State private var locator: OpenSCADLocator

    init() {
        // The chosen OpenSCAD's libraries join the library search.
        let libraries = LibraryAccess()
        _libraries = State(initialValue: libraries)
        _locator = State(initialValue: OpenSCADLocator(libraries: libraries))
    }

    var body: some Scene {
        DocumentGroup { document in
            SCADDocumentView(document: document)
                .environment(appearance)
                .environment(libraries)
                .environment(locator)
        } makeDocument: { _, _ in
            SCADDocument()
        }
        .commands {
            FindCommands()
            CompletionCommands()
            FoldCommands()
            NavigateCommands()
            RefactorCommands()
            ModelCommands()
            #if DEBUG
            CommandMenu("Debug") {
                SpikesMenuButton()
                SampleMarkersMenuButton()
                // To see Render's first-time sheet and panel again.
                Button("Forget OpenSCAD") { locator.forget() }
            }
            #endif
        }

        Settings {
            EditorSettingsView()
                .environment(appearance)
                .environment(libraries)
                .environment(locator)
        }

        #if DEBUG
        Window("Spikes", id: SpikesView.windowID) {
            SpikesView()
        }
        #endif
    }
}
