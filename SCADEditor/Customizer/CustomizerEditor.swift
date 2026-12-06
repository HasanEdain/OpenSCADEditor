import Foundation

/// How the customizer panel's changes reach the window's editor
/// (`customizer-edit`): the panel calls `set`, and the editor's coordinator,
/// which attaches itself, writes the value through the text view.
final class CustomizerEditor {

    /// Writes a parameter's value as part of the user's action `phase`.
    var apply: (_ name: String, _ value: CustomizerParameter.Value, _ phase: CustomizerPhase) -> Void = { _, _, _ in }

    func set(_ name: String, to value: CustomizerParameter.Value, phase: CustomizerPhase) {
        apply(name, value, phase)
    }
}
