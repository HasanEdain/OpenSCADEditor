import SwiftUI

@main struct MyApp: App {

    @State private var appearance = EditorAppearance()
    @State private var libraries: LibraryAccess
    @State private var locator: OpenSCADLocator
    // Read once, as the app launches (`OpenSCADFeatureAccess`).
    @State private var features = OpenSCADFeatureAccess()
    @State private var renderWindow = RenderWindowModel()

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
                .environment(features)
                .environment(renderWindow)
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
            // View › Show Inspector (⌃⌘I): the customizer (`CustomizerPanel`).
            InspectorCommands()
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
                .environment(features)
        }

        // Renders show here when the toolbar's chooser says so. It reopens
        // at launch, with the first editor window, only if it was open at
        // quit (`RenderWindowFeed`), and keeps its own size and place
        // (`WindowFrameAutosave`): state restoration, which macOS may skip,
        // has no part in either.
        Window(RenderWindowModel.title, id: RenderWindowModel.windowID) {
            RenderWindowView()
                .environment(renderWindow)
        }
        .defaultSize(width: 640, height: 480)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        #if DEBUG
        Window("Spikes", id: SpikesView.windowID) {
            SpikesView()
        }
        #endif
    }
}
