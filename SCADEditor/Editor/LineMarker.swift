import Foundation

/// A message shown at the end of the line it is about: what it says, what
/// kind it is, where in the text it points, and an optional action. View
/// state, never in the text or undo.
nonisolated struct LineMarker: Identifiable {

    /// OpenSCAD's three kinds of message, the editor's own note (a
    /// shadowed variable, which OpenSCAD doesn't mention), what an `echo`
    /// printed, and a folded region's lines, shown on its opening line.
    enum Kind: Hashable {
        case error, warning, deprecated, note, echo, folded

        init(_ severity: Diagnostic.Severity) {
            switch severity {
            case .error: self = .error
            case .warning: self = .warning
            case .deprecated: self = .deprecated
            }
        }
    }

    /// Which part of the analysis found it: evaluation runs only when the
    /// file has no syntax error. A render's come from OpenSCAD itself
    /// (`RenderMarkers`), and last until the next render.
    enum Stage: Hashable {
        case analysis, evaluation, render
    }

    let id = UUID()
    /// The UTF-16 offset in the text the message is about; its line is the
    /// marker's line. It moves as text is edited before it.
    var location: Int
    let kind: Kind
    let message: String
    let action: MarkerAction?
    /// The UTF-16 offset of what caused it, in the text analysed: where it
    /// is, except for a syntax error, shown at the token after its cause.
    let cause: Int
    let stage: Stage
    /// How many times it came, the same message at the same place: once per
    /// pass of a loop that runs it (`decide-repeated-warnings`).
    var count: Int

    init(location: Int, kind: Kind, message: String, action: MarkerAction? = nil,
         cause: Int? = nil, stage: Stage = .analysis, count: Int = 1) {
        self.location = location
        self.kind = kind
        self.message = message
        self.action = action
        self.cause = cause ?? location
        self.stage = stage
        self.count = count
    }

    /// `×N` when it came more than once, as the badge and the list show it.
    var countText: String? {
        count > 1 ? "×\(count)" : nil
    }

    /// The message with its count, as hover text gives it.
    var summary: String {
        countText.map { "\(message) \($0)" } ?? message
    }
}
