import SwiftUI

/// Onboarding's opening: what the rows below are for, and on a launch after
/// a release that added rows, which are new.
struct OnboardingWelcomeSection: View {

    let newRows: [PermissionRow]

    var body: some View {
        Section {
            Text("Welcome to SCADEditor")
                .font(.title2)
            Text("macOS lets SCADEditor read only what you give it. Below is everything it may ask for, and why. Each is optional: skip any now, and SCADEditor asks on the line that needs it.")
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            if !newRows.isEmpty {
                Label("New since you last looked: \(newRows.map(\.title).formatted(.list(type: .and))).",
                      systemImage: "sparkles")
                    .textSelection(.enabled)
            }
        }
    }
}

#Preview("First launch") {
    Form { OnboardingWelcomeSection(newRows: []) }
        .formStyle(.grouped)
}

#Preview("Rows added") {
    Form { OnboardingWelcomeSection(newRows: [.openSCADLibrary, .openSCADFeatures]) }
        .formStyle(.grouped)
}
