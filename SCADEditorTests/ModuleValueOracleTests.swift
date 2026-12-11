import Foundation
import Testing
@testable import SCADEditor

/// The built-in modules' warnings about their argument values, the editor's
/// against OpenSCAD 2026.10.31's on the probe of
/// `Spikes/BuiltinModuleValues.md`: every message on a line, in order, for
/// each line whose kinds have all landed (`ModuleValueKind.landed`).
@Suite("Built-in module values — checked by OpenSCAD", .timeLimit(.minutes(2)))
struct ModuleValueOracleTests {

    private static let isPinned = GoldenAnswers.openSCADIsPinned
    private static let features = Array(ExperimentalBuiltins.modules.values)

    @Test(.enabled(if: isPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func theEditorWarnsOfEveryLandedKindAsOpenSCADDoes() async throws {
        let probes = ModuleValueProbe.all()
        let lines = probes.map(\.line)
        let openSCAD = try await OpenSCADProbeRun.messages(lines, enabling: Self.features)
        let tree = Parser.parse(SourceText(OpenSCADProbeRun.text(lines)))
        let evaluation = await Evaluation.run(tree, features: Set(Self.features))
        var editor: [Int: [String]] = [:]
        for diagnostic in evaluation.diagnostics { editor[diagnostic.line, default: []].append(diagnostic.message) }
        var warnedKinds: Set<ModuleValueKind> = []
        for (index, probe) in probes.enumerated() {
            let expected = (openSCAD[index + 1] ?? []).map(OpenSCADProbeRun.words)
            if !expected.isEmpty { warnedKinds.formUnion(probe.kinds) }
            guard probe.kinds.isSubset(of: ModuleValueKind.landed) else { continue }
            #expect(editor[index + 1] ?? [] == expected, "\(probe.line)")
        }
        // Each kind warns somewhere: the probes reach every one of OpenSCAD's checks.
        #expect(warnedKinds == Set(ModuleValueKind.allCases))
    }
}
