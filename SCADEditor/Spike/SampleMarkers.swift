#if DEBUG
import Foundation
import os

/// Debug builds only: sample line markers for every open editor, from the
/// Debug menu, so marker placement can be checked before anything produces
/// real ones (`editor-diagnostics`).
enum SampleMarkers {

    static let notification = Notification.Name("SCADEditor.showSampleMarkers")
    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "spike")

    /// One of each severity on the first lines of `text`, three on one line,
    /// one with an action, and one on the last line.
    static func markers(for text: NSString) -> [LineMarker] {
        var lineStarts: [Int] = []
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byLines, .substringNotRequired]) {
            _, range, _, _ in lineStarts.append(range.location)
        }
        guard let first = lineStarts.first, let last = lineStarts.last else { return [] }
        let second = lineStarts.dropFirst().first ?? first
        let third = lineStarts.dropFirst(2).first ?? second
        return [
            LineMarker(location: first, severity: .error, message: "syntax error"),
            LineMarker(location: second, severity: .warning, message: "Can't read BOSL2/std.scad",
                       action: MarkerAction(title: "Grant access…") { logger.notice("sample marker action pressed") }),
            LineMarker(location: third, severity: .warning, message: "Ignoring unknown variable \"u\""),
            LineMarker(location: third, severity: .error, message: "Assertion 'false' failed"),
            LineMarker(location: third, severity: .deprecated,
                       message: "Variable names starting with digits (\"2x\") will be removed in future releases."),
            LineMarker(location: last, severity: .deprecated,
                       message: "\"x\" was assigned on line 1 of \"../lib/parts.scad\" but was overwritten"),
        ]
    }
}
#endif
