import AppKit
import SwiftUI

/// The onboarding window: shown at launch while a permission row is unseen
/// (`OnboardingSeen`), and from Help › Permissions…. However it closes, every
/// row counts as seen. Continue closes it and, with no document open, shows
/// the Open panel, as a launch without onboarding does.
struct OnboardingWindow: View {

    static let windowID = "onboarding"
    static let title = "Welcome to SCADEditor"

    @Environment(\.dismissWindow) private var dismissWindow
    private let seen: OnboardingSeen
    /// Read once, before this showing marks every row seen.
    @State private var newRows: [PermissionRow]

    init(seen: OnboardingSeen = OnboardingSeen()) {
        self.seen = seen
        _newRows = State(initialValue: seen.newRows)
    }

    var body: some View {
        OnboardingView(newRows: newRows) {
            seen.markAllSeen()
            dismissWindow(id: Self.windowID)
            if NSDocumentController.shared.documents.isEmpty {
                NSDocumentController.shared.openDocument(nil)
            }
        }
        .onDisappear { seen.markAllSeen() }
    }
}

#Preview {
    OnboardingWindow(seen: OnboardingSeen(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard))
        .frame(height: OnboardingView.height)
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
        .environment(OpenSCADLocator(store: BookmarkStore(key: BookmarkStore.openSCADKey, defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
        .environment(OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
}
