import SwiftUI

/// Onboarding's content: a welcome, the permission rows Settings shows
/// (`PermissionRow`), and where to find them again, with Continue.
struct OnboardingView: View {

    static let width: CGFloat = 560
    static let height: CGFloat = 720

    let newRows: [PermissionRow]
    let finish: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Form {
                OnboardingWelcomeSection(newRows: newRows)
                OpenSCADSection()
                GrantedFoldersSection()
                OpenSCADLibrarySection()
                OpenSCADFeaturesSection()
            }
            .formStyle(.grouped)
            HStack {
                Text("All of these are in Settings too, and this window in Help › Permissions…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Spacer()
                Button("Continue", action: finish)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: Self.width, minHeight: Self.height / 2)
    }
}

#Preview("First launch") {
    OnboardingView(newRows: [], finish: {})
        .frame(height: OnboardingView.height)
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
        .environment(OpenSCADLocator(store: BookmarkStore(key: BookmarkStore.openSCADKey, defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
        .environment(OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
}

#Preview("Rows added") {
    OnboardingView(newRows: [.openSCADFeatures], finish: {})
        .frame(height: OnboardingView.height)
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
        .environment(OpenSCADLocator(store: BookmarkStore(key: BookmarkStore.openSCADKey, defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
        .environment(OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard)))
}
