import AppKit
import SwiftUI

/// The Shortcuts tab: the keys read from the app's menus when it shows,
/// and again each time the app becomes active, as after changing one in
/// System Settings.
struct ShortcutsTab: View {

    @State private var groups: [ShortcutGroup] = []

    var body: some View {
        ShortcutsPane(groups: groups)
            .task {
                groups = ShortcutCatalog.groups(in: NSApp.mainMenu)
                for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                    groups = ShortcutCatalog.groups(in: NSApp.mainMenu)
                }
            }
    }
}

#Preview {
    ShortcutsTab()
}
