import Foundation
import Testing
@testable import SCADEditor

extension CSGShape {

    static let openSCAD = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")

    /// OpenSCAD's flattened CSG of `text`, normalized: the pinned OpenSCAD
    /// exports it from a file in a folder of its own, removed after, with
    /// the experimental `features` enabled.
    static func exported(from text: String, features: [String] = []) async throws -> CSGShape {
        let folder = FileManager.default.temporaryDirectory.appending(path: "CSGShape-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "model.scad"), csg = folder.appending(path: "model.csg")
        try text.write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: openSCAD, arguments: features.map { "--enable=\($0)" } + [
            "-o", csg.path(percentEncoded: false), file.path(percentEncoded: false),
        ])
        let written = try String(contentsOf: csg, encoding: .utf8)
        #expect(!written.isEmpty, "OpenSCAD wrote no CSG:\n\(result.output)")
        return parse(written).normalized(topLevelApart: features.contains(ChildGrouping.lazyUnionFeature))
    }
}
