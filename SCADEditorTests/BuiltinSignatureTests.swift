import Foundation
import Testing
@testable import SCADEditor

/// The built-in signatures completion inserts: one for every built-in, each
/// module's slots a prefix of its real parameters and each function's
/// count what it takes, as OpenSCAD 2026.10.31 says when run.
@Suite("Built-in signatures — checked by OpenSCAD", .timeLimit(.minutes(2)))
struct BuiltinSignatureTests {

    private static let openSCAD = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")
    private static let isPinned =
        (Bundle(url: GoldenAnswers.openSCADApp)?.infoDictionary?["CFBundleVersion"] as? String) == OpenSCADVersion.required
    /// The last line, which proves OpenSCAD ran every line before it.
    private static let end = "probe-end"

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
        let folder = FileManager.default.temporaryDirectory.appending(path: "Signatures-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "probes.scad")
        let text = (probes.map(\.line) + ["echo(\"\(Self.end)\");"]).joined(separator: "\n") + "\n"
        try text.write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: Self.openSCAD, arguments: [
            "-o", folder.appending(path: "probes.csg").path(percentEncoded: false), file.path(percentEncoded: false),
        ])
        #expect(result.output.contains(Self.end), "OpenSCAD stopped before the last line:\n\(result.output)")
        let warnings = Self.warningsByLine(result.output)
        for (index, probe) in probes.enumerated() {
            let onLine = warnings[index + 1] ?? []
            switch probe.expectation {
            case .warns(let text): #expect(onLine.contains { $0.contains(text) }, "\(probe.checks): \(probe.line)")
            case .silent(let text): #expect(!onLine.contains { $0.contains(text) }, "\(probe.checks): \(onLine)")
            case .clean: #expect(onLine.isEmpty, "\(probe.checks): \(onLine)")
            }
        }
    }

    /// OpenSCAD's warnings and errors, by the line they name.
    private static func warningsByLine(_ log: String) -> [Int: [String]] {
        var byLine: [Int: [String]] = [:]
        for message in log.split(separator: "\n").map(String.init)
        where message.hasPrefix("WARNING") || message.hasPrefix("ERROR") {
            guard let marker = message.range(of: ", line ", options: .backwards),
                  let line = Int(message[marker.upperBound...].prefix { $0.isNumber }) else { continue }
            byLine[line, default: []].append(message)
        }
        return byLine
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
