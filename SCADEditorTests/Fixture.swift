import Foundation
@testable import SCADEditor

/// One fixture from the repo's `Fixtures/`, parsed, with its markers.
struct Fixture {

    /// The repo's `Fixtures/` folder, from this file's compile-time path.
    static let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Fixtures", directoryHint: .isDirectory)

    /// Every fixture's path below `Fixtures/`, sorted, e.g. `Scope/IfScope.scad`.
    static let allPaths: [String] = {
        let urls = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "scad" } ?? []
        let prefix = folder.path(percentEncoded: false)
        return urls.map { String($0.path(percentEncoded: false).dropFirst(prefix.count)) }.sorted()
    }()

    /// Reads the files a fixture uses and includes: beside it only, since a
    /// fixture never relies on an installed library.
    static let loader = FileSourceLoader(resolver: LibraryResolver(searchPath: LibrarySearchPath(folders: [])))

    /// Every fixture's file, in the order of `allPaths`.
    static var allURLs: [URL] { allPaths.map { folder.appending(path: $0) } }

    let path: String
    let source: SourceText
    let tree: SyntaxTree
    let expected: [ExpectedMessage]

    /// Loads and parses the fixture at `path` below `Fixtures/`.
    init(_ path: String) throws {
        let url = Self.folder.appending(path: path)
        let text = try String(contentsOf: url, encoding: .utf8)
        self.path = path
        source = SourceText(text, file: SourceFileID(url))
        tree = Parser.parse(source)
        expected = ExpectedMessage.markers(in: text)
    }
}
