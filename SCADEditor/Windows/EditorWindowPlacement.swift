import CoreGraphics

/// Where an editor window opens, from the frames around it, in AppKit's
/// screen coordinates (y up). In order:
/// - the file's own saved frame, while its title bar is on an attached screen;
/// - one title bar down and right of the foremost editor window, at its
///   size; where that would leave the screen's usable area, the top-left
///   of it instead; and when the foremost window fills the screen, exactly
///   its frame;
/// - with no editor window open, the last editor window's frame, on screen;
/// - otherwise nothing, leaving the window where SwiftUI puts it.
nonisolated struct EditorWindowPlacement: Equatable {

    /// Which rule placed the window, for the log.
    enum Rule: String {
        case saved, cascade, filling, wrapped, last
    }

    let frame: CGRect
    let rule: Rule

    /// One title bar: how far each new window steps down and right.
    static let step: CGFloat = 28
    /// How close to the screen's usable size a window must be to fill it.
    static let fillTolerance: CGFloat = 1

    /// `screens` are the usable areas (`NSScreen.visibleFrame`) of the attached displays.
    static func place(saved: CGRect?, foremost: CGRect?, last: CGRect?, screens: [CGRect]) -> EditorWindowPlacement? {
        if let saved, isUsable(saved), isReachable(saved, on: screens) {
            return EditorWindowPlacement(frame: saved, rule: .saved)
        }
        if let foremost, isUsable(foremost) {
            return cascade(from: foremost, screens: screens)
        }
        if let last, isUsable(last), isReachable(last, on: screens) {
            return EditorWindowPlacement(frame: last, rule: .last)
        }
        return nil
    }

    /// The next window after `foremost`, on the screen it's on.
    static func cascade(from foremost: CGRect, screens: [CGRect]) -> EditorWindowPlacement? {
        guard let screen = screen(of: foremost, among: screens) else { return nil }
        if foremost.width >= screen.width - fillTolerance, foremost.height >= screen.height - fillTolerance {
            return EditorWindowPlacement(frame: foremost, rule: .filling)
        }
        let next = foremost.offsetBy(dx: step, dy: -step)
        if screen.contains(next) {
            return EditorWindowPlacement(frame: next, rule: .cascade)
        }
        let topLeft = CGRect(x: screen.minX, y: screen.maxY - foremost.height, width: foremost.width, height: foremost.height)
        return EditorWindowPlacement(frame: topLeft, rule: .wrapped)
    }

    /// The screen holding the middle of `frame`, else the one it overlaps most.
    static func screen(of frame: CGRect, among screens: [CGRect]) -> CGRect? {
        let middle = CGPoint(x: frame.midX, y: frame.midY)
        if let holding = screens.first(where: { $0.contains(middle) }) { return holding }
        let overlaps = screens.map { (screen: $0, area: area($0.intersection(frame))) }.filter { $0.area > 0 }
        return overlaps.max { $0.area < $1.area }?.screen
    }

    /// Whether the frame's title bar is on a screen, so the window can be grabbed and moved.
    static func isReachable(_ frame: CGRect, on screens: [CGRect]) -> Bool {
        let titleBar = CGRect(x: frame.minX, y: frame.maxY - step, width: frame.width, height: step)
        return screens.contains { area($0.intersection(titleBar)) > 0 }
    }

    /// A frame with a finite origin and a positive, finite size.
    static func isUsable(_ frame: CGRect) -> Bool {
        [frame.minX, frame.minY, frame.width, frame.height].allSatisfy(\.isFinite) && frame.width > 0 && frame.height > 0
    }

    private static func area(_ rect: CGRect) -> CGFloat {
        rect.isNull ? 0 : rect.width * rect.height
    }
}
