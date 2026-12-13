#if DEBUG
import AppKit

/// A spike's findings shown at once, beside the report file they are written to.
enum SpikeAlert {

    static func show(_ title: String, _ lines: [String]) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = lines.joined(separator: "\n\n")
        alert.runModal()
    }
}
#endif
