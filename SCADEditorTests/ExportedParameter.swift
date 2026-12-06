import Foundation
@testable import SCADEditor

/// One parameter as OpenSCAD's `--export-format=param` JSON gives it, and as
/// the same shape made from the editor's reading, so the two compare value
/// by value (OpenSCAD writes numbers as floats).
struct ExportedParameter: Equatable, CustomStringConvertible {

    var name = ""
    var type = ""
    var initial: CustomizerParameter.Value = .number(0)
    var group: String?
    var caption: String?
    var min: Double?
    var step: Double?
    var max: Double?
    var options: [String]?
    var maxLength: Int?

    var description: String {
        "\(name) \(type) \(initial) group=\(group ?? "-") caption=\(caption ?? "-") min=\(min.map { "\($0)" } ?? "-") "
            + "step=\(step.map { "\($0)" } ?? "-") max=\(max.map { "\($0)" } ?? "-") options=\(options ?? []) maxLength=\(maxLength.map { "\($0)" } ?? "-")"
    }

    /// The parameters in OpenSCAD's JSON export.
    static func parse(_ data: Data) throws -> [ExportedParameter] {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let list = root?["parameters"] as? [[String: Any]] ?? []
        return list.map { item in
            var parameter = ExportedParameter()
            parameter.name = item["name"] as? String ?? ""
            parameter.type = item["type"] as? String ?? ""
            parameter.initial = value(item["initial"]) ?? .number(.nan)
            parameter.group = item["group"] as? String
            parameter.caption = item["caption"] as? String
            parameter.min = item["min"] as? Double
            parameter.step = item["step"] as? Double
            parameter.max = item["max"] as? Double
            parameter.maxLength = item["maxLength"] as? Int
            parameter.options = (item["options"] as? [[String: Any]])?.map { option in
                "\(option["name"] as? String ?? ""):\(value(option["value"]).map { "\($0)" } ?? "?")"
            }
            return parameter
        }
    }

    /// A JSON value: `JSONSerialization` gives booleans and numbers alike as
    /// `NSNumber`, told apart by their Core Foundation type.
    private static func value(_ any: Any?) -> CustomizerParameter.Value? {
        if let number = any as? NSNumber {
            return CFGetTypeID(number) == CFBooleanGetTypeID() ? .boolean(number.boolValue) : .number(number.doubleValue)
        }
        if let string = any as? String { return .string(string) }
        if let list = any as? [NSNumber] { return .vector(list.map(\.doubleValue)) }
        return nil
    }

    /// The editor's reading in the export's shape.
    init(_ parameter: CustomizerParameter) {
        name = parameter.name
        initial = parameter.initial
        group = parameter.group
        caption = parameter.caption
        switch parameter.initial {
        case .number, .vector: type = "number"
        case .string: type = "string"
        case .boolean: type = "boolean"
        }
        switch parameter.control {
        case .spinbox(let step): self.step = step
        case .slider(let slider), .vector(let slider?): (min, step, max) = (slider.min, slider.step, slider.max)
        case .dropdown(let options): self.options = options.map { "\($0.name):\($0.value)" }
        case .text(let maxLength): self.maxLength = maxLength
        case .checkbox, .vector(nil): break
        }
    }

    init() {}
}
