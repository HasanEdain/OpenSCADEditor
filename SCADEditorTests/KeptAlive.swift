import AppKit

/// What a test used the find bar with (windows, finders, their clients),
/// kept until the tests end. After a find, AppKit updates the find
/// indicator on a delay and retains neither the text view nor a finder's
/// client; one freed when its test returned crashed the test host there
/// (`NSTextFinderIndicatorManager _delayedUpdate`, 2026-11-28).
@MainActor
enum KeptAlive {
    private static var objects: [AnyObject] = []

    static func keep(_ object: AnyObject) {
        objects.append(object)
    }
}
