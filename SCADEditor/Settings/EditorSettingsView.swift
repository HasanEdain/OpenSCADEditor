import SwiftUI

/// The app's Settings, in tabs: the editor's preferences, the theme's
/// colors, the folders it may read, and the commands' shortcuts. All but
/// the shortcuts are kept in the app's key-value storage, never in a `.scad`
/// file; the shortcuts are macOS's, shown here (`ShortcutCatalog`).
struct EditorSettingsView: View {

    private static let width: CGFloat = 600
    private static let height: CGFloat = 640

    var body: some View {
        TabView {
            Tab("Editor", systemImage: "character.cursor.ibeam") {
                Form {
                    EditorPreferencesSection()
                    ModelAxesSection()
                    OpenSCADSection()
                    OpenSCADFeaturesSection()
                }
                .formStyle(.grouped)
            }
            Tab("Colors", systemImage: "paintpalette") {
                ThemeColorsPane()
            }
            Tab("Folders", systemImage: "folder") {
                Form {
                    GrantedFoldersSection()
                    OpenSCADLibrarySection()
                }
                    .formStyle(.grouped)
            }
            Tab("Shortcuts", systemImage: "keyboard") {
                ShortcutsTab()
            }
        }
        .frame(width: Self.width, height: Self.height)
    }
}

#Preview {
    EditorSettingsView()
        .environment(EditorAppearance())
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.settings") ?? .standard)))
        .environment(OpenSCADLocator(store: BookmarkStore(key: BookmarkStore.openSCADKey, defaults: UserDefaults(suiteName: "preview.settings") ?? .standard)))
        .environment(OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: UserDefaults(suiteName: "preview.settings") ?? .standard)))
}
