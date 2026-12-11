import SwiftUI

/// Help › Permissions…: onboarding's window again, at any time.
struct OnboardingCommands: Commands {

    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .help) {
            Button("Permissions…") { openWindow(id: OnboardingWindow.windowID) }
        }
    }
}
