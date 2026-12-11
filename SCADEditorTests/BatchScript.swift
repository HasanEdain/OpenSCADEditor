import Foundation
@testable import SCADEditor

/// Runs `Tools/scad-batch` from the repo, as a user would, with its files in
/// a fresh folder of the test's own.
struct BatchScript {

    static let script = Fixture.folder.deletingLastPathComponent().appending(path: "Tools/scad-batch")
    /// The script's exit status when it refuses a batch before running anything.
    static let refused: Int32 = 2
    /// Its exit status when a set failed to render.
    static let failed: Int32 = 1
    /// Longest a batch in a test may take.
    private static let timeout: Duration = .seconds(120)

    /// The folder the test's files live in, made fresh.
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "BatchScript/\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    /// Writes `text` to `name` in the folder and returns its path.
    @discardableResult
    func write(_ text: String, to name: String) throws -> String {
        let url = folder.appending(path: name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url.path(percentEncoded: false)
    }

    /// A parameter-set file holding `sets`, each name and its JSON object,
    /// written in this order (repeats kept).
    func writeSets(_ sets: [(name: String, values: String)]) throws -> String {
        let body = sets.map { "\(Self.quoted($0.name)): \($0.values)" }.joined(separator: ",\n    ")
        return try write("{\n  \"fileFormatVersion\": \"1\",\n  \"parameterSets\": {\n    \(body)\n  }\n}\n", to: "sets.json")
    }

    /// `name` as a JSON string.
    static func quoted(_ name: String) -> String {
        let escaped = name.unicodeScalars.map { scalar -> String in
            switch scalar {
            case "\"": "\\\""
            case "\\": "\\\\"
            case _ where scalar.value < 0x20: String(format: "\\u%04x", scalar.value)
            default: String(scalar)
            }
        }
        return "\"\(escaped.joined())\""
    }

    /// The script run with `arguments`.
    func run(_ arguments: [String]) async throws -> ProcessResult {
        try await ProcessRunner.run(
            executable: URL(filePath: "/bin/zsh"),
            arguments: [Self.script.path(percentEncoded: false)] + arguments,
            workingFolder: folder,
            timeout: Self.timeout)
    }

    /// The file names `--list` prints for `sets`, in `formats`.
    func listed(_ sets: [(name: String, values: String)], formats: [String] = []) async throws -> ProcessResult {
        let model = try write("cube(1);\n", to: "model.scad")
        let file = try writeSets(sets)
        return try await run(["--list"] + formats.flatMap { ["--format", $0] } + [model, file])
    }
}
