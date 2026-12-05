import SwiftUI

@main struct MyApp: App {

    @State private var appearance = EditorAppearance()
    @State private var libraries: LibraryAccess
    @State private var locator: OpenSCADLocator
    @State private var renderWindow = RenderWindowModel()
    /// Whether the Render window opens at launch, read once as the app starts.
    private let rendersWindowAtLaunch: Bool

    init() {
        // The chosen OpenSCAD's libraries join the library search.
        let libraries = LibraryAccess()
        _libraries = State(initialValue: libraries)
        _locator = State(initialValue: OpenSCADLocator(libraries: libraries))
        let defaults = UserDefaults.standard
        let placement = defaults.string(forKey: ModelViewPlacement.storageKey).flatMap(ModelViewPlacement.init) ?? .standard
        rendersWindowAtLaunch = RenderWindowModel.opensAtLaunch(placement: placement,
                                                                wasOpen: defaults.bool(forKey: RenderWindowModel.openKey))
    }

    var body: some Scene {
        DocumentGroup { document in
            SCADDocumentView(document: document)
                .environment(appearance)
                .environment(libraries)
                .environment(locator)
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

        // Renders show here when the toolbar's chooser says so. It opens at
        // launch only if it was open at quit, and keeps its own size and
        // place (`WindowFrameAutosave`) rather than relying on state
        // restoration, which macOS may skip.
        Window(RenderWindowModel.title, id: RenderWindowModel.windowID) {
            RenderWindowView()
                .environment(renderWindow)
        }
        .defaultSize(width: 640, height: 480)
        .defaultLaunchBehavior(rendersWindowAtLaunch ? .presented : .suppressed)
        .restorationBehavior(.disabled)

        #if DEBUG
        Window("Spikes", id: SpikesView.windowID) {
            SpikesView()
        }
        #endif
    }
}
