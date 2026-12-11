import Foundation
@testable import SCADEditor

/// One line of a file OpenSCAD runs to check the built-in signatures, and
/// what its log must say about that line.
struct SignatureProbe {

    enum Expectation {
        /// A warning holding this text, on this line.
        case warns(String)
        /// No warning holding this text on this line.
        case silent(String)
        /// No warning at all on this line.
        case clean
    }

    let line: String
    let expectation: Expectation
    /// What it checks, for a failure's message.
    let checks: String

    /// `count` positional `undef`s, then `extra`.
    static func arguments(_ count: Int, then extra: String? = nil) -> String {
        (Array(repeating: "undef", count: count) + (extra.map { [$0] } ?? [])).joined(separator: ", ")
    }

    /// For each slot of each module: its name is a parameter, at its position;
    /// a vector slot takes a vector. For each function: it takes that many arguments.
    static func all(modules: [String: BuiltinSignature] = BuiltinSignatures.modules,
                    functions: [String: BuiltinSignature] = BuiltinSignatures.functions) -> [SignatureProbe] {
        var probes: [SignatureProbe] = []
        for (name, signature) in modules.sorted(by: { $0.key < $1.key }) {
            for (position, slot) in signature.slots.enumerated() {
                let named = "\(slot.parameter) = undef"
                probes.append(SignatureProbe(line: "\(name)(\(arguments(position, then: named)));",
                                             expectation: .silent("overrides positional argument"),
                                             checks: "\(name): \(slot.parameter) isn't before position \(position)"))
                probes.append(SignatureProbe(line: "\(name)(\(arguments(position, then: named)));",
                                             expectation: .silent("not specified as parameter"),
                                             checks: "\(name) takes \(slot.parameter)"))
                probes.append(SignatureProbe(line: "\(name)(\(arguments(position + 1, then: named)));",
                                             expectation: .warns("argument \"\(slot.parameter)\" overrides positional argument"),
                                             checks: "\(name): \(slot.parameter) is at position \(position)"))
                if case .vector(_, let components) = slot {
                    let vector = "[" + components.map { _ in "1" }.joined(separator: ", ") + "]"
                    probes.append(SignatureProbe(line: "\(name)(\(arguments(position, then: vector)));", expectation: .clean,
                                                 checks: "\(name) takes a vector of \(components.count) as \(slot.parameter)"))
                }
            }
        }
        for (index, (name, signature)) in functions.sorted(by: { $0.key < $1.key }).enumerated() {
            let ones = signature.slots.map { _ in "1" }.joined(separator: ", ")
            probes.append(SignatureProbe(line: "f\(index) = \(name)(\(ones));",
                                         expectation: .silent("number of parameters does not match"),
                                         checks: "\(name) takes \(signature.slots.count) arguments"))
        }
        return probes
    }
}
