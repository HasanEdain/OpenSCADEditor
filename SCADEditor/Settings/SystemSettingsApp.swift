import AppKit
import os

/// Opens the System Settings app, where App Shortcuts changes the app's
/// keys. Only the app itself: macOS documents no link to one of its pages.
@MainActor
enum SystemSettingsApp {

    static let bundleIdentifier = "com.apple.systempreferences"

    nonisolated private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "settings")

    static func open() {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            logger.error("System Settings wasn't found to open")
            return
        }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error {
                logger.error("System Settings didn't open: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
