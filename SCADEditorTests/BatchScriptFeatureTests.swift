import Foundation
import Testing
@testable import SCADEditor

/// `scad-batch` enabling the experimental features OpenSCAD's own
/// preferences turn on, as the app's renders do (`ENGINEERING_LOCAL.md`).
/// The test host's home is its container, so each test names its
/// preferences file with `--preferences`.
@Suite("Batch script — OpenSCAD's experimental features")
struct BatchScriptFeatureTests {

    /// A model that renders only with `vector-swizzle` on.
    private static let swizzling = "assert([1, 2, 3].zy == [3, 2]);\ncube(1);\n"

    /// A preferences file holding `settings`, written as a binary property
    /// list, as macOS keeps OpenSCAD's.
    private func preferences(_ settings: [String: Any], in batch: BatchScript) throws -> String {
        let url = batch.folder.appending(path: "org.openscad.OpenSCAD.plist")
        try PropertyListSerialization.data(fromPropertyList: settings, format: .binary, options: 0).write(to: url)
        return url.path(percentEncoded: false)
    }

    /// The swizzling model's one set rendered with `extra` arguments.
    private func render(_ batch: BatchScript, _ extra: [String]) async throws -> ProcessResult {
        let model = try batch.write(Self.swizzling, to: "model.scad")
        let sets = try batch.writeSets([("a", "{}")])
        return try await batch.run(extra + [model, sets, batch.folder.appending(path: "out").path(percentEncoded: false)])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFeatureTurnedOnIsEnabled() async throws {
        let batch = try BatchScript()
        // Data values, as OpenSCAD's own file holds, and keys that aren't features.
        let file = try preferences(["feature.vector-swizzle": true, "feature.roof": false,
                                    "window": Data([0, 1, 2]), "editor.fontsize": 12], in: batch)
        let result = try await render(batch, ["--preferences", file])
        #expect(result.exitCode == 0, "\(result.output)")
        #expect(result.output.contains("features: vector-swizzle\n"), "\(result.output)")
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFeatureTurnedOffIsNot() async throws {
        let batch = try BatchScript()
        let file = try preferences(["feature.vector-swizzle": false], in: batch)
        let result = try await render(batch, ["--preferences", file])
        #expect(result.exitCode == BatchScript.failed)
        #expect(result.output.contains("features: none\n"), "\(result.output)")
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func noPreferencesFileRendersWithNone() async throws {
        let batch = try BatchScript()
        let result = try await render(batch, ["--preferences", batch.folder.appending(path: "none.plist").path(percentEncoded: false)])
        #expect(result.exitCode == BatchScript.failed)
        #expect(result.output.contains("no OpenSCAD preferences at"), "\(result.output)")
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aValueThatIsntABooleanIsLeftOffAndSaid() async throws {
        let batch = try BatchScript()
        let file = try preferences(["feature.vector-swizzle": 1, "feature.roof": true], in: batch)
        let result = try await render(batch, ["--preferences", file])
        #expect(result.exitCode == BatchScript.failed)
        #expect(result.output.contains("feature.vector-swizzle isn't on or off"), "\(result.output)")
        #expect(result.output.contains("features: roof\n"), "\(result.output)")
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"),
          arguments: ["not a property list <", "just some text"])
    func aFileThatIsntSettingsIsRefused(_ text: String) async throws {
        let batch = try BatchScript()
        let file = try batch.write(text, to: "bad.plist")
        let result = try await render(batch, ["--preferences", file])
        #expect(result.exitCode == BatchScript.refused)
        #expect(result.output.contains("can't read OpenSCAD's preferences"), "\(result.output)")
        #expect(!FileManager.default.fileExists(atPath: batch.folder.appending(path: "out").path(percentEncoded: false)))
    }
}
