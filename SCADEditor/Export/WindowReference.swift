import AppKit

/// The window a SwiftUI view sits in, kept by `WindowReader` for AppKit
/// calls that need it (saving the window's document, a sheet on it).
final class WindowReference {
    weak var window: NSWindow?
}
