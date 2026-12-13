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
            OnboardingCommands()
            #if DEBUG
            CommandMenu("Debug") {
                SpikesMenuButton()
                SampleMarkersMenuButton()
                RelatedFileSpikeMenuButton()
                ExportBookmarkSpikeMenuButtons()
                // To see Render's first-time sheet and panel again.
                Button("Forget OpenSCAD") { locator.forget() }
                // To see onboarding at the next launch.
                Button("Forget Onboarding") {
                    UserDefaults.standard.removeObject(forKey: OnboardingSeen.key)
                }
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

        // Onboarding: at launch while a permission row is unseen, and from
        // Help › Permissions…. Decided as the app launches, so a launch
        // showing it once marks it seen for the next.
        Window(OnboardingWindow.title, id: OnboardingWindow.windowID) {
            OnboardingWindow()
                .environment(libraries)
                .environment(locator)
                .environment(features)
        }
        .defaultSize(width: OnboardingView.width, height: OnboardingView.height)
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(OnboardingSeen().shouldShow ? .presented : .suppressed)
        .restorationBehavior(.disabled)

        #if DEBUG
        Window("Spikes", id: SpikesView.windowID) {
            SpikesView()
        }
        #endif
    }
}
