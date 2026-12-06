import Foundation

/// The control a parameter's comment on its line gives it, as OpenSCAD
/// 2026.10.31 reads one (`Spikes/CustomizerReading.md`): the comment, trimmed,
/// is `[…]` exactly (anything else after the brackets makes it no
/// annotation), or a number alone. A boolean is a checkbox whatever it says.
nonisolated enum CustomizerAnnotation {

    typealias Parameter = CustomizerParameter

    /// The control for `value` with `comment` (its text after `//`), or with none.
    static func control(for value: Parameter.Value, comment: String?) -> Parameter.Control {
        let text = comment?.trimmingCharacters(in: .whitespaces) ?? ""
        let bracketed = text.hasPrefix("[") && text.hasSuffix("]") ? String(text.dropFirst().dropLast()) : nil
        let number = Double(text)
        switch value {
        case .boolean:
            return .checkbox
        case .vector:
            return .vector(bracketed.flatMap(range))
        case .string:
            if let bracketed, range(bracketed) == nil { return .dropdown(options(bracketed, initial: value)) }
            return .text(maxLength: number.flatMap { Int(exactly: $0) })
        case .number(let initial):
            if let bracketed, let slider = range(bracketed) {
                return .slider(widened(slider, toHold: initial, minWritten: bracketed.contains(":")))
            }
            if let bracketed { return .dropdown(options(bracketed, initial: value)) }
            return .spinbox(step: number ?? defaultStep)
        }
    }

    static let defaultStep = 1.0

    /// `max`, `min:max` or `min:step:max`, every part a number; `nil` otherwise.
    private static func range(_ text: String) -> Parameter.Slider? {
        guard !text.contains(",") else { return nil }
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
            .map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard !parts.contains(nil) else { return nil }
        let numbers = parts.compactMap { $0 }
        guard let first = numbers.first, let last = numbers.last else { return nil }
        switch numbers.count {
        case 1: return Parameter.Slider(min: 0, step: defaultStep, max: first)
        case 2: return Parameter.Slider(min: first, step: defaultStep, max: last)
        case 3: return numbers[safe: 1].map { Parameter.Slider(min: first, step: $0, max: last) }
        default: return nil
        }
    }

    /// OpenSCAD moves an end the comment wrote to hold the initial value,
    /// warning in its export; `[max]`'s implied min of 0 is never moved.
    private static func widened(_ slider: Parameter.Slider, toHold initial: Double, minWritten: Bool) -> Parameter.Slider {
        Parameter.Slider(min: minWritten && initial < slider.min ? initial : slider.min, step: slider.step,
                         max: initial > slider.max ? initial : slider.max)
    }

    /// A dropdown's items, `value` or `value:label`, a value a number or a
    /// string (quoted or bare); the initial value first when they lack it.
    private static func options(_ text: String, initial: Parameter.Value) -> [Parameter.Option] {
        let options = split(text, on: ",").map { item -> Parameter.Option in
            let parts = split(item, on: ":", limit: 1)
            let value = Self.value(parts.first ?? "")
            let label = parts.count > 1 ? unquoted(parts[1]) : nil
            return Parameter.Option(name: label ?? name(of: value), value: value)
        }
        guard !options.contains(where: { $0.value == initial }) else { return options }
        return [Parameter.Option(name: name(of: initial), value: initial)] + options
    }

    private static func value(_ text: String) -> Parameter.Value {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if !trimmed.hasPrefix("\""), let number = Double(trimmed) { return .number(number) }
        return .string(unquoted(trimmed))
    }

    /// What a dropdown shows for `value`: a number as OpenSCAD writes it.
    static func name(of value: Parameter.Value) -> String {
        switch value {
        case .number(let number): Value.number(number).echoed
        case .string(let string): string
        case .boolean(let flag): flag ? "true" : "false"
        case .vector(let numbers): Value.vector(numbers.map(Value.number)).echoed
        }
    }

    private static func unquoted(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2, trimmed.hasPrefix("\""), trimmed.hasSuffix("\"") else { return trimmed }
        return String(trimmed.dropFirst().dropLast())
    }

    /// `text` split at `separator` outside double quotes, at most `limit` times.
    private static func split(_ text: String, on separator: Character, limit: Int = .max) -> [String] {
        var parts: [String] = [], current = "", quoted = false, splits = 0
        for character in text {
            if character == "\"" { quoted.toggle() }
            if character == separator, !quoted, splits < limit {
                parts.append(current)
                current = ""
                splits += 1
            } else {
                current.append(character)
            }
        }
        return parts + [current]
    }
}
