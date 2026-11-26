import Foundation
import Testing
@testable import SCADEditor

/// A document including BOSL2, as most BOSL2 models start: it resolves with
/// no warnings, and the test reports how long resolving took with the
/// caches cold and then warm, and finding the warnings, for comparing
/// before and after a change (this build's configuration; Release is about
/// 7 times faster than Debug).
@Suite("Library benchmark — a document including BOSL2")
struct LibraryBenchmarkTests {

    private static let document = "include <BOSL2/std.scad>\ncuboid(10);\n"
    private static let listedWarnings = 10

    @Test(.enabled(if: PinnedLibrary.allFetched,
                   "the pinned libraries aren't fetched; run \(PinnedLibrary.fetchScript) from a shell"))
    func aBOSL2IncludeResolvesWithoutWarnings() {
        let libraries = PinnedLibrary.repo.appending(path: "Libraries", directoryHint: .isDirectory)
        let loader = FileSourceLoader(resolver: LibraryResolver(searchPath: LibrarySearchPath(folders: [libraries])))
        let clock = ContinuousClock()
        let cache = UsedFileCache()
        let tree = Parser.parse(SourceText(Self.document))
        var resolution: ScopeResolution?
        let resolving = clock.measure { resolution = ScopeResolution(tree, loader: loader, cache: cache) }
        let again = clock.measure { resolution = ScopeResolution(tree, loader: loader, cache: cache) }
        guard let resolution else { return }
        var warnings: [Diagnostic] = []
        let warning = clock.measure { warnings = resolution.warnings() }
        let lines = resolution.trees.values.reduce(0) { $0 + $1.source.lineCount }
        print("BOSL2 include: \(resolution.trees.count) files, \(lines) lines; resolved in \(resolving), "
              + "again in \(again), warnings found in \(warning)")
        let listed = warnings.prefix(Self.listedWarnings).map { "\($0.file.name):\($0.line): \($0.message)" }
        #expect(warnings.count == 0, "\(warnings.count) warnings:\n\(listed.joined(separator: "\n"))")
    }
}
