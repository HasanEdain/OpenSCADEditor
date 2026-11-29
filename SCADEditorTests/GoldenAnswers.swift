import Foundation
@testable import SCADEditor

/// OpenSCAD's own answers for fixtures, written by `golden.sh` into the
/// container (`ENGINEERING_LOCAL.md`, `Spikes/GoldenInTests.md`): the tests
/// run in the app's sandbox and can't write into the repo's `Golden/`. A set
/// of fixtures is a corpus of its own, regenerated unless its last run
/// finished and none of its fixtures changed since. Tests asking for the same set
/// at once share one run: two runs into one corpus would interleave their
/// logs.
actor GoldenAnswers {

    static let shared = GoldenAnswers()

    static let openSCADApp = URL(filePath: "/Applications/OpenSCAD.app", directoryHint: .isDirectory)
    /// Whether the OpenSCAD installed is the pinned version, for tests that run it themselves.
    static let openSCADIsPinned =
        (Bundle(url: openSCADApp)?.infoDictionary?["CFBundleVersion"] as? String) == OpenSCADVersion.required
    /// The one script both corpora use, reused from the engine's repo, never copied.
    static let script = PinnedLibrary.repo.deletingLastPathComponent()
        .appending(path: "3DBooleanRender/Tools/golden.sh")
    /// Why the answers can't be made here, for a test's skip message; `nil`
    /// when they can.
    static let unavailableReason: String? = {
        let version = Bundle(url: openSCADApp)?.infoDictionary?["CFBundleVersion"] as? String
        if version != OpenSCADVersion.required {
            return "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"
        }
        if !FileManager.default.fileExists(atPath: script.path(percentEncoded: false)) {
            return "golden.sh isn't at ~Programming/3DBooleanRender/Tools"
        }
        return nil
    }()
    static var isAvailable: Bool { unavailableReason == nil }

    /// Longest a set's run may take: OpenSCAD renders each fixture several times.
    private static let timeout: Duration = .seconds(600)

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    /// Written into a corpus when a run finishes, listing its fixtures, so an
    /// interrupted run is never taken for a finished one.
    private static let stampName = "finished.txt"

    /// Each set's run, by name, while it runs and after.
    private var runs: [String: Task<URL, any Error>] = [:]

    /// The folder holding the answers for `paths` (below `Fixtures/`), made
    /// fresh if need be. `name` names the set's folder.
    func corpus(named name: String, for paths: [String]) async throws -> URL {
        if let run = runs[name] { return try await run.value }
        let run = Task { try await Self.make(named: name, for: paths) }
        runs[name] = run
        return try await run.value
    }

    private static func make(named name: String, for paths: [String]) async throws -> URL {
        let corpus = FileManager.default.temporaryDirectory.appending(path: "Golden/\(name)", directoryHint: .isDirectory)
        let list = paths.joined(separator: "\n").appending("\n")
        let stamp = corpus.appending(path: stampName)
        guard !isFresh(corpus, paths, list: list) else { return corpus }
        try FileManager.default.createDirectory(at: corpus, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: stamp)
        try list.write(to: corpus.appending(path: "fixtures.txt"), atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(
            executable: URL(filePath: "/usr/bin/env"),
            arguments: ["HOME=\(RealHome.url.path(percentEncoded: false))", "/bin/zsh",
                        script.path(percentEncoded: false), corpus.path(percentEncoded: false),
                        Fixture.folder.path(percentEncoded: false)],
            timeout: timeout)
        guard result.exitCode == 0 else {
            throw Failure(description: "golden.sh failed (\(result.exitCode.map(String.init) ?? "timed out")):\n\(result.output)")
        }
        try list.write(to: stamp, atomically: true, encoding: .utf8)
        return corpus
    }

    /// Whether a run for exactly `list` finished in `corpus`, and every
    /// fixture's copy there still matches the repo's and has its log.
    private static func isFresh(_ corpus: URL, _ paths: [String], list: String) -> Bool {
        guard (try? String(contentsOf: corpus.appending(path: stampName), encoding: .utf8)) == list else { return false }
        return paths.allSatisfy { path in
            let copy = corpus.appending(path: path)
            let log = copy.deletingPathExtension().appendingPathExtension("log")
            guard FileManager.default.fileExists(atPath: log.path(percentEncoded: false)),
                  let made = try? Data(contentsOf: copy),
                  let source = try? Data(contentsOf: Fixture.folder.appending(path: path)) else { return false }
            return made == source
        }
    }
}
