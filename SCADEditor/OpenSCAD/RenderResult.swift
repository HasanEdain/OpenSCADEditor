import Foundation

/// What one render gives: how it ended, the messages OpenSCAD printed on
/// the way (`RenderMessages`), which a failed render has too, and the
/// built-ins it said need an experimental feature that wasn't enabled
/// (`OpenSCADFeatures.notEnabled(in:)`).
nonisolated struct RenderResult: Equatable, Sendable {
    let outcome: RenderOutcome
    var messages: RenderMessages = .none
    var notEnabled: [String] = []
}
