import Foundation

/// One customizer parameter of a file, as OpenSCAD 2026.10.31 reads it
/// (`CustomizerReader`, `Spikes/CustomizerReading.md`): its name, the value
/// it is assigned, the control that sets it, its group and caption, and
/// where its value is written, for editing it.
nonisolated struct CustomizerParameter: Equatable, Sendable {

    /// A value a parameter can hold: only these literals make one.
    enum Value: Equatable, Sendable {
        case number(Double)
        case boolean(Bool)
        case string(String)
        case vector([Double])
    }

    /// One choice of a dropdown: what it shows, and the value it sets.
    struct Option: Equatable, Sendable {
        let name: String
        let value: Value
    }

    /// A slider's ends and step, as OpenSCAD gives them: min may pass max
    /// once it widens them to hold the initial value, so no range type.
    struct Slider: Equatable, Sendable {
        let min: Double
        let step: Double
        let max: Double
    }

    /// What sets the value.
    enum Control: Equatable, Sendable {
        /// A number field stepping by `step` (1 unless the comment gives one).
        case spinbox(step: Double)
        /// A slider, widened to hold the initial value.
        case slider(Slider)
        /// One of `options`, the initial value first when the list lacks it.
        case dropdown([Option])
        case checkbox
        /// A text field, of at most `maxLength` characters when given.
        case text(maxLength: Int?)
        /// A field per number, each a slider when the comment gives a range.
        case vector(Slider?)
    }

    let name: String
    let initial: Value
    let control: Control
    /// Its `/* [Group] */`; `nil` after a block comment that names none.
    let group: String?
    /// The last line of the line comment just above it.
    let caption: String?
    /// The value's text in the file.
    let valueRange: SourceRange
}
