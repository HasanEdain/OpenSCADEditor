import Foundation
import Testing
@testable import SCADEditor

/// The refactorings' case, `Refactoring/RenameCase.scad`: every definition
/// in it can be renamed, and renaming them all leaves the model OpenSCAD
/// 2026.10.31 makes exactly as it was.
@Suite("Rename — on the knob", .serialized, .timeLimit(.minutes(2)))
struct RenameCaseTests {

    private static let path = "Refactoring/RenameCase.scad"
    private static let openSCAD = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")
    private static let isPinned =
        (Bundle(url: GoldenAnswers.openSCADApp)?.infoDictionary?["CFBundleVersion"] as? String) == OpenSCADVersion.required

    /// Renames every definition in `text` but `$` variables, which rename
    /// refuses by design, one after another, each to its name with
    /// `_renamed` after it, analysing the text again each time.
    private static func renameEverything(in text: String) throws -> (text: String, count: Int) {
        var text = text
        var count = 0
        let names = Set(ScopeResolution(Parser.parse(SourceText(text))).bindings.map(\.name)).filter { !$0.hasPrefix("$") }
        for name in names.sorted() {
            let source = SourceText(text)
            let resolution = ScopeResolution(Parser.parse(source))
            guard let definition = resolution.bindings.first(where: { $0.name == name }) else { continue }
            switch RenamePlan.make(renaming: definition.location, to: name + "_renamed", in: resolution, source: source) {
            case .success(let plan):
                text = plan.applied(to: source)
                count += 1
            case .failure(let refusal):
                Issue.record("\(name): \(refusal.message)")
            }
        }
        return (text, count)
    }

    @Test func everyDefinitionCanBeRenamed() throws {
        let fixture = try Fixture(Self.path)
        let (renamed, count) = try Self.renameEverything(in: fixture.source.text)
        #expect(count == 15)                     // 7 parameters, 2 modules and their 4, step and angle
        #expect(renamed.contains("radius_renamed = 15;") && !renamed.contains("\nradius = 15;"))
        #expect(renamed.contains("module around_renamed(count_renamed, distance_renamed)"))
        #expect(renamed.contains("around_renamed(grip_count_renamed, radius_renamed)"))
        #expect(renamed.contains("$fn = 48;"))
        // Parses as cleanly as before.
        #expect(Parser.parse(SourceText(renamed)).diagnostics.isEmpty)
    }

    @Test(.enabled(if: isPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func renamingEverythingLeavesTheModelUnchanged() async throws {
        let fixture = try Fixture(Self.path)
        let (renamed, _) = try Self.renameEverything(in: fixture.source.text)
        let before = try await Self.csg(of: fixture.source.text)
        let after = try await Self.csg(of: renamed)
        #expect(!before.isEmpty)
        #expect(after == before)
    }

    /// OpenSCAD's flattened model of `text`: built-in geometry only, no names of the file's own.
    private static func csg(of text: String) async throws -> String {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Rename-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "knob.scad"), output = folder.appending(path: "knob.csg")
        try text.write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: openSCAD, arguments: [
            "-o", output.path(percentEncoded: false), file.path(percentEncoded: false),
        ])
        try #require(result.succeeded, "OpenSCAD failed:\n\(result.output)")
        return try String(contentsOf: output, encoding: .utf8)
    }
}
