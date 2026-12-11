import Foundation
import Testing
@testable import SCADEditor

/// The built-in signatures completion inserts: one for every built-in, each
/// module's slots a prefix of its real parameters and each function's
/// count what it takes, as OpenSCAD 2026.10.31 says when run.
@Suite("Built-in signatures — checked by OpenSCAD", .timeLimit(.minutes(2)))
struct BuiltinSignatureTests {

    private static let isPinned = GoldenAnswers.openSCADIsPinned

    @Test func everyBuiltinHasASignature() {
        #expect(Set(BuiltinSignatures.modules.keys) == BuiltinNames.modules)
        #expect(Set(BuiltinSignatures.functions.keys) == BuiltinNames.functions)
    }

    @Test func aVectorSlotIsTheOnlySlotAndComesFirst() {
        for (name, signature) in BuiltinSignatures.modules {
            for (position, slot) in signature.slots.enumerated() {
                if case .vector = slot { #expect(position == 0 && signature.slots.count == 1, "\(name)") }
            }
        }
    }

    @Test(.enabled(if: isPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func openSCADAgreesWithEverySlot() async throws {
        let probes = SignatureProbe.all()
        let warnings = try await OpenSCADProbeRun.messages(probes.map(\.line))
        for (index, probe) in probes.enumerated() {
            let onLine = warnings[index + 1] ?? []
            switch probe.expectation {
            case .warns(let text): #expect(onLine.contains { $0.contains(text) }, "\(probe.checks): \(probe.line)")
            case .silent(let text): #expect(!onLine.contains { $0.contains(text) }, "\(probe.checks): \(onLine)")
            case .clean: #expect(onLine.isEmpty, "\(probe.checks): \(onLine)")
            }
        }
    }

    @Test func aUserModulesParametersComeFromItsDefinitionInOrder() throws {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <lib.scad>\nmodule box(w, h = 2, d) {}\nfunction f(x) = x;\nmodule bare() {}\nbox();",
            "/m/lib.scad": "module part(size, center = false) {}",
        ])
        let resolution = files.resolve("/m/a.scad")
        func parameters(of name: String) -> [String]? {
            resolution.bindings.first { $0.name == name && ($0.kind == .module || $0.kind == .function) }
                .flatMap { resolution.parameterNames(of: $0.location) }
        }
        #expect(parameters(of: "box") == ["w", "h", "d"])
        #expect(parameters(of: "f") == ["x"])
        #expect(parameters(of: "bare") == [])
        #expect(parameters(of: "part") == ["size", "center"])                    // from the used file
        let use = try #require(resolution.uses.first { $0.name == "box" })
        #expect(resolution.parameterNames(of: use.location) == nil)             // a use isn't a definition
    }
}
