import Foundation

/// What one render gives: how it ended, the messages OpenSCAD printed on
/// the way (`RenderMessages`), which a failed render has too, and the
/// built-ins it said need an experimental feature that wasn't enabled
/// (`OpenSCADFeatures.notEnabled(in:)`), and the files it couldn't read.
nonisolated struct RenderResult: Equatable, Sendable {
    let outcome: RenderOutcome
    var messages: RenderMessages = .none
    var notEnabled: [String] = []
    /// The files it couldn't read for want of a grant (`UnreadFile`).
    var unreadFiles: [UnreadFile] = []
}
