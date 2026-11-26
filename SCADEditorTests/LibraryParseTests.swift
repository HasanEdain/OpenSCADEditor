import Foundation
import Testing
@testable import SCADEditor

/// Every file of four popular libraries parses with no syntax error, as
/// OpenSCAD 2026.10.31 parses them all. Real code uses the language in ways
/// hand-written fixtures miss: its first run found 23 false errors in BOSL2.
@Suite("Library parse check — BOSL2, BOSL, NopSCADlib and MCAD")
struct LibraryParseTests {

    /// How many failures one library's message lists before saying how many more.
    private static let listedFailures = 10

    @Test("Every file parses",
          .enabled(if: PinnedLibrary.allFetched,
                   "the pinned libraries aren't fetched; run \(PinnedLibrary.fetchScript) from a shell"),
          arguments: PinnedLibrary.all)
    func everyFileParses(_ library: PinnedLibrary) throws {
        let files = library.scadFiles
        #expect(!files.isEmpty, "\(library.name) has no .scad files")
        var failures: [String] = []
        for file in files {
            let text = try String(contentsOf: file.url, encoding: .utf8)
            for diagnostic in Parser.parse(SourceText(text)).diagnostics {
                failures.append("\(file.path):\(diagnostic.line): \(diagnostic.message)")
            }
        }
        let listed = failures.prefix(Self.listedFailures).joined(separator: "\n")
        let more = failures.count > Self.listedFailures ? "\n… and \(failures.count - Self.listedFailures) more" : ""
        #expect(failures.isEmpty, "\(library.name): \(failures.count) syntax errors in \(files.count) files\n\(listed)\(more)")
    }

    @Test func thePinListNamesFourLibrariesAtFullCommits() {
        let fullCommitLength = 40
        #expect(PinnedLibrary.all.map(\.name) == ["BOSL2", "BOSL", "NopSCADlib", "MCAD"])
        #expect(PinnedLibrary.all.allSatisfy { $0.commit.count == fullCommitLength && $0.commit.allSatisfy(\.isHexDigit) })
    }
}
