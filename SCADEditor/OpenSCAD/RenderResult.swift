import Foundation

/// What one render gives: how it ended, and the messages OpenSCAD printed
/// on the way (`RenderMessages`), which a failed render has too.
nonisolated struct RenderResult: Equatable, Sendable {
    let outcome: RenderOutcome
    var messages: RenderMessages = .none
}
