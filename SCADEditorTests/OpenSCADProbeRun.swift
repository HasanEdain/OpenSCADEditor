import Foundation
import Testing
@testable import SCADEditor

/// Runs probe lines, one statement a line, through the pinned OpenSCAD and
/// gives its warnings and errors by the line they name. A last line proves
/// OpenSCAD ran every line before it; a run that stops early fails.
enum OpenSCADProbeRun {

    static let openSCAD = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")
    /// The last line's echo.
    private static let end = "probe-end"

    /// The probes' file, the end line after them.
    static func text(_ lines: [String]) -> String {
        (lines + ["echo(\"\(end)\");"]).joined(separator: "\n") + "\n"
    }

    /// Each line's messages as OpenSCAD writes them, `WARNING: … line N`.
    static func messages(_ lines: [String], enabling features: [String] = []) async throws -> [Int: [String]] {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Probes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "probes.scad")
        try text(lines).write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: openSCAD, arguments: features.map { "--enable=\($0)" } + [
            "-o", folder.appending(path: "probes.csg").path(percentEncoded: false), file.path(percentEncoded: false),
        ])
        #expect(result.output.contains(end), "OpenSCAD stopped before the last line:\n\(result.output)")
        var byLine: [Int: [String]] = [:]
        for message in result.output.split(separator: "\n").map(String.init)
        where message.hasPrefix("WARNING") || message.hasPrefix("ERROR") {
            guard let marker = message.range(of: ", line ", options: .backwards),
                  let line = Int(message[marker.upperBound...].prefix { $0.isNumber }) else { continue }
            byLine[line, default: []].append(message)
        }
        return byLine
    }

    /// A message's own words: `WARNING: x in file f, line 3` is `x`.
    static func words(_ message: String) -> String {
        let afterKind = message.firstRange(of: ": ").map { String(message[$0.upperBound...]) } ?? message
        return afterKind.range(of: " in file ", options: .backwards).map { String(afterKind[..<$0.lowerBound]) }
            ?? afterKind
    }
}
