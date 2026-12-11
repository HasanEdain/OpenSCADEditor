import Foundation

/// `text`, `sphere`'s `style`, `linear_extrude` and `rotate_extrude`: the
/// parameters checked for their type, in the order each module reads them.
/// `undef`, as when a parameter is left out, is never warned of.
nonisolated extension ModuleValueWarnings {

    /// The types a parameter may be checked for.
    enum Expected: String {
        case string, number
    }

    /// `text`'s parameters, in the order it reads them.
    static let textParameters: [(name: String, type: Expected)] = [
        ("size", .number), ("em", .number), ("text", .string), ("spacing", .number), ("font", .string),
        ("direction", .string), ("language", .string), ("script", .string), ("halign", .string), ("valign", .string),
    ]
    /// The styles `sphere` knows; any other string is `"orig"`.
    static let sphereStyles: Set<String> = ["orig", "octa"]

    /// `module(..., name=value) Invalid type: …` when `value` is neither
    /// `undef` nor `expected`; `sphere`'s says no module name.
    static func typeCheck(_ module: String, _ name: String, _ value: Value, _ expected: Expected) -> String? {
        if case .undef = value { return nil }
        guard value.typeName != expected.rawValue else { return nil }
        return "\(module)(..., \(name)=\(value.echoed)) Invalid type: expected \(expected.rawValue), found \(value.typeName)"
    }

    static func text(_ value: Lookup) -> [String] {
        textParameters.compactMap { typeCheck("text", $0.name, value($0.name), $0.type) }
    }

    /// `sphere`'s `style`: a string, and one it knows, written as given.
    static func sphereStyle(_ style: Value) -> [String] {
        if let message = typeCheck("", "style", style, .string) { return [message] }
        guard case .string(let text) = style, !sphereStyles.contains(text) else { return [] }
        return ["sphere(style=\"\(text)\") is not \"orig\" or \"octa\", using \"orig\""]
    }

    /// `linear_extrude`: `v`, then `height` (or `h`, when `height` is
    /// `undef`), `scale`, and the two counts.
    static func linearExtrude(_ value: Lookup) -> [String] {
        var warnings: [String] = []
        let v = value("v")
        if v != .undef, VectorConversion.numbers(v, count: 3) == nil {
            warnings.append("v when specified should be a 3d vector")
        }
        if value("height") != .undef, value("h") != .undef { warnings.append("Specified both \"height\" and \"h\"") }
        let height = value("height") == .undef ? value("h") : value("height")
        if height != .undef, height.number?.isFinite != true {
            warnings.append("height when specified should be a number")
        }
        let scale = value("scale")
        let scaleConverts = scale == .undef || scale.number?.isFinite == true
            || VectorConversion.numbers(scale, count: 2)?.allSatisfy(\.isFinite) == true
        if !scaleConverts { warnings.append("linear_extrude(..., scale=\(scale.echoed)) could not be converted") }
        for name in ["slices", "segments"] {
            let count = value(name)
            if let message = typeCheck("linear_extrude", name, count, .number) {
                warnings.append(message)
            } else if let number = count.number, !number.isFinite {
                warnings.append("linear_extrude(..., \(name)=\(count.echoed)) argument cannot be infinite or nan")
            }
        }
        return warnings
    }

    /// `rotate_extrude`: `angle` and its short name together.
    static func rotateExtrude(_ value: Lookup) -> [String] {
        value("angle") != .undef && value("a") != .undef ? ["Specified both \"angle\" and \"a\""] : []
    }
}
