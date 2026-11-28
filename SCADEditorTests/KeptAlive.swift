import AppKit

/// Windows a test used the find bar in, kept until the tests end. After a
/// find, AppKit updates the find indicator on a delay and doesn't retain
/// the text view; a window freed when its test returned crashed the test
/// host there (`NSTextFinderIndicatorManager _delayedUpdate`, 2026-11-28).
@MainActor
enum KeptAlive {
    private static var windows: [NSWindow] = []

    static func keep(_ window: NSWindow) {
        windows.append(window)
    }
}
