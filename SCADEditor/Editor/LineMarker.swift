import Foundation

/// A message shown at the end of the line it is about: what it says, how
/// severe it is, where in the text it points, and an optional action. View
/// state, never in the text or undo.
struct LineMarker: Identifiable {
    let id = UUID()
    /// The UTF-16 offset in the text the message is about; its line is the
    /// marker's line. It moves as text is edited before it.
    var location: Int
    let severity: Diagnostic.Severity
    let message: String
    let action: MarkerAction?

    init(location: Int, severity: Diagnostic.Severity, message: String, action: MarkerAction? = nil) {
        self.location = location
        self.severity = severity
        self.message = message
        self.action = action
    }
}
