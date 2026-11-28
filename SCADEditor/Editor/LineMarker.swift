import Foundation

/// A message shown at the end of the line it is about: what it says, what
/// kind it is, where in the text it points, and an optional action. View
/// state, never in the text or undo.
nonisolated struct LineMarker: Identifiable {

    /// OpenSCAD's three kinds of message, and what an `echo` printed.
    enum Kind: Hashable {
        case error, warning, deprecated, echo

        init(_ severity: Diagnostic.Severity) {
            switch severity {
            case .error: self = .error
            case .warning: self = .warning
            case .deprecated: self = .deprecated
            }
        }
    }

    let id = UUID()
    /// The UTF-16 offset in the text the message is about; its line is the
    /// marker's line. It moves as text is edited before it.
    var location: Int
    let kind: Kind
    let message: String
    let action: MarkerAction?

    init(location: Int, kind: Kind, message: String, action: MarkerAction? = nil) {
        self.location = location
        self.kind = kind
        self.message = message
        self.action = action
    }
}
