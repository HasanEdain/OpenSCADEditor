import Foundation
import Testing
@testable import SCADEditor

/// Which built-in modules take children, as OpenSCAD 2026.10.31 says when
/// run: it warns `does not support child modules` for exactly the others,
/// the gated modules with their features enabled.
@Suite("Built-in modules taking children — checked by OpenSCAD", .timeLimit(.minutes(2)))
struct BuiltinChildrenTests {

    private static let openSCAD = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")
    private static let warning = "does not support child modules"
    /// Arguments a module can't run without: a failed `assert` stops OpenSCAD.
    private static let arguments = ["assert": "true"]

    @Test func theTableNamesOnlyBuiltinModules() {
        #expect(BuiltinNames.modulesTakingChildren.isSubset(of: BuiltinNames.modules))
        #expect(ExperimentalBuiltins.modulesTakingChildren.isSubset(of: Set(ExperimentalBuiltins.modules.keys)))
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func openSCADAgreesWithTheTable() async throws {
        // The gated modules too, their features enabled.
        let names = BuiltinNames.modules.union(ExperimentalBuiltins.modules.keys).sorted()
        let features = Set(ExperimentalBuiltins.modules.values).sorted().map { "--enable=\($0)" }
        let folder = FileManager.default.temporaryDirectory.appending(path: "Children-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "probes.scad")
        // One call a line, each with a child; the line number names the module.
        try (names.map { "\($0)(\(Self.arguments[$0] ?? "")) cube(1);" }.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: Self.openSCAD, arguments: features + [
            "-o", folder.appending(path: "probes.csg").path(percentEncoded: false), file.path(percentEncoded: false),
        ])
        let refusing = Set(result.output.split(separator: "\n").filter { $0.contains(Self.warning) }.compactMap { line in
            line.range(of: "line ", options: .backwards).flatMap { Int(line[$0.upperBound...]) }.flatMap { names[safe: $0 - 1] }
        })
        let taking = BuiltinNames.modulesTakingChildren.union(ExperimentalBuiltins.modulesTakingChildren)
        #expect(Set(names).subtracting(refusing) == taking, "OpenSCAD's log:\n\(result.output)")
    }
}
