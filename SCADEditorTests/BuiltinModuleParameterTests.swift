import Foundation
import Testing
@testable import SCADEditor

/// The built-in modules' full parameter lists, and the editor's argument
/// warnings on them, against OpenSCAD 2026.10.31's when run.
@Suite("Built-in module parameters — checked by OpenSCAD", .timeLimit(.minutes(2)))
struct BuiltinModuleParameterTests {

    private static let isPinned = GoldenAnswers.openSCADIsPinned
    /// The modules whose arguments OpenSCAD doesn't check.
    private static let unchecked: Set<String> = ["echo", BuiltinNames.loopModule]
    private static let features = Array(ExperimentalBuiltins.modules.values)
    /// The words of OpenSCAD's argument warnings; others on a probe's line
    /// (an `undef` size, a missing file) are about values, not this table.
    private static let argumentWarnings = ["Too many unnamed arguments supplied", "not specified as parameter",
                                           "overrides positional argument", "supplied more than once"]

    @Test func everyCheckedBuiltinModuleHasItsParameters() {
        let expected = BuiltinNames.modules.subtracting(Self.unchecked).union(ExperimentalBuiltins.modules.keys)
        #expect(Set(BuiltinModuleParameters.modules.keys) == expected)
    }

    @Test func everyCompletionSlotIsTheParameterAtItsPosition() {
        for (name, signature) in BuiltinSignatures.modules where !Self.unchecked.contains(name) {
            for (position, slot) in signature.slots.enumerated() {
                #expect(BuiltinModuleParameters.modules[name]?[safe: position] == slot.parameter, "\(name)")
            }
        }
    }

    /// For each module: each parameter by name at its position, and one
    /// place later; as many unnamed arguments as it has parameters, and one
    /// more; an unknown name; a name given twice. `assert` gets `true`, so
    /// it passes.
    private static func probes() -> [String] {
        var lines: [String] = []
        for (name, parameters) in BuiltinModuleParameters.modules.sorted(by: { $0.key < $1.key }) {
            let filler = name == "assert" ? "true" : "undef"
            func call(_ unnamed: Int, then extra: String...) -> String {
                "\(name)(" + (Array(repeating: filler, count: unnamed) + extra).joined(separator: ", ") + ");"
            }
            for (position, parameter) in parameters.enumerated() {
                lines.append(call(position, then: "\(parameter) = \(filler)"))
                lines.append(call(position + 1, then: "\(parameter) = \(filler)"))
            }
            lines.append(call(parameters.count))
            lines.append(call(parameters.count + 1))
            // `assert` needs its condition, or it fails and OpenSCAD stops.
            let leading = name == "assert" ? 1 : 0
            lines.append(call(leading, then: "probe_unknown = \(filler)"))
            lines.append(call(leading, then: "$fn = 1", "$fn = 2"))
        }
        return lines
    }

    @Test(.enabled(if: isPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func theEditorWarnsOfEveryProbeAsOpenSCADDoes() async throws {
        let lines = Self.probes()
        let openSCAD = try await OpenSCADProbeRun.messages(lines, enabling: Self.features)
        let tree = Parser.parse(SourceText(OpenSCADProbeRun.text(lines)))
        let evaluation = await Evaluation.run(tree, features: Set(Self.features))
        var editor: [Int: [String]] = [:]
        for diagnostic in evaluation.diagnostics { editor[diagnostic.line, default: []].append(diagnostic.message) }
        func aboutArguments(_ messages: [String]) -> [String] {
            messages.filter { message in Self.argumentWarnings.contains { message.contains($0) } }
        }
        var tooMany = 0
        for (index, line) in lines.enumerated() {
            let expected = aboutArguments((openSCAD[index + 1] ?? []).map(OpenSCADProbeRun.words))
            #expect(aboutArguments(editor[index + 1] ?? []) == expected, "\(line)")
            tooMany += expected.filter { $0.contains(Self.argumentWarnings[0]) }.count
        }
        // Each module's one-too-many line warns: the probes reached OpenSCAD's checks.
        #expect(tooMany >= BuiltinModuleParameters.modules.count)
    }
}
