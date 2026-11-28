import Foundation
import Testing
@testable import SCADEditor

/// Library files are parsed once, and used files resolved once, while
/// nothing they read changes.
@Suite("Library cache — parse and resolve a library once")
struct LibraryCacheTests {

    // MARK: Parsing

    /// A folder of its own in the temporary folder, removed afterwards.
    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    private func loader(_ cache: ParseCache) -> FileSourceLoader {
        FileSourceLoader(resolver: LibraryResolver(searchPath: LibrarySearchPath(folders: [])), cache: cache)
    }

    private func text(_ loaded: LoadedSource) -> String? {
        guard case .loaded(let file) = loaded else { return nil }
        return file.tree.source.text
    }

    @Test func anUnchangedFileIsParsedOnce() throws {
        try withFolder { folder in
            try "x = 1;".write(to: folder.appending(path: "lib.scad"), atomically: true, encoding: .utf8)
            let cache = ParseCache()
            let document = SourceFileID(folder.appending(path: "doc.scad"))
            #expect(text(loader(cache).load("lib.scad", from: document)) == "x = 1;")
            #expect(text(loader(cache).load("lib.scad", from: document)) == "x = 1;")
            #expect(cache.parses == 1)
        }
    }

    @Test func aChangedFileIsParsedAgain() throws {
        try withFolder { folder in
            let file = folder.appending(path: "lib.scad")
            try "x = 1;".write(to: file, atomically: true, encoding: .utf8)
            let cache = ParseCache()
            let document = SourceFileID(folder.appending(path: "doc.scad"))
            _ = loader(cache).load("lib.scad", from: document)
            // Same size, later date: only the date says it changed.
            try "x = 2;".write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(60)],
                                                  ofItemAtPath: file.path(percentEncoded: false))
            #expect(text(loader(cache).load("lib.scad", from: document)) == "x = 2;")
            #expect(cache.parses == 2)
        }
    }

    /// A file whose date or size can't be read (a cloud file not yet
    /// downloaded) exists, so it is read, just not cached.
    @Test func aFileWithoutAVersionIsReadUncached() throws {
        try withFolder { folder in
            try "x = 1;".write(to: folder.appending(path: "lib.scad"), atomically: true, encoding: .utf8)
            let cache = ParseCache()
            let loader = FileSourceLoader(resolver: LibraryResolver(searchPath: LibrarySearchPath(folders: [])),
                                          cache: cache, versionOf: { _ in nil })
            #expect(text(loader.load("lib.scad", from: SourceFileID(folder.appending(path: "doc.scad")))) == "x = 1;")
            #expect(cache.parses == 0)
        }
    }

    @Test func aMissingFileIsMissing() throws {
        try withFolder { folder in
            let cache = ParseCache()
            let loaded = loader(cache).load("none.scad", from: SourceFileID(folder.appending(path: "doc.scad")))
            guard case .missing = loaded else {
                Issue.record("expected .missing, got \(loaded)")
                return
            }
            #expect(cache.parses == 0)
        }
    }

    // MARK: Resolving used files

    private static let library = [
        "/m/a.scad": "use <lib.scad>\necho(f(), g());\nm();",
        "/m/lib.scad": "include <parts.scad>\nuse <other.scad>\nfunction f() = k;\nk = 1;\nk = 2;",
        "/m/parts.scad": "module m() {}",
        "/m/other.scad": "function g() = 0;",
    ]

    /// Uses, bindings and warnings as comparable text.
    private func summary(_ resolution: ScopeResolution) -> [String] {
        let uses = resolution.uses.map { "\($0.location.file.name):\($0.range.start.utf8) \($0.name) \($0.resolution)" }
        let bindings = resolution.bindings.map { "\($0.location.file.name):\($0.nameRange.start.utf8) \($0.name)" }
        let warnings = resolution.warnings().map { "\($0.file.name):\($0.line) \($0.message)" }
        return (uses + bindings + warnings).sorted()
    }

    @Test func anUnchangedUsedFileIsResolvedOnceWithTheSameResult() {
        let files = MemoryLoader(files: Self.library)
        let cache = UsedFileCache()
        let first = files.resolve("/m/a.scad", cache: cache)
        let second = files.resolve("/m/a.scad", cache: cache)
        #expect(cache.reuses == 1)
        #expect(summary(second) == summary(first))
        #expect(summary(second) == summary(files.resolve("/m/a.scad")))
        #expect(Set(second.trees.keys) == Set(first.trees.keys))
    }

    @Test func aChangeToAnyFileItReadsResolvesItAgain() {
        let cache = UsedFileCache()
        _ = MemoryLoader(files: Self.library).resolve("/m/a.scad", cache: cache)
        // parts.scad, which lib.scad includes, changes.
        var changed = Self.library
        changed["/m/parts.scad"] = "module renamed() {}"
        let files = MemoryLoader(files: changed)
        let resolution = files.resolve("/m/a.scad", cache: cache)
        // lib.scad is resolved again; other.scad, which it uses and which
        // didn't change, is the one reuse.
        #expect(cache.reuses == 1)
        #expect(resolution.warnings().map(\.message).contains(Diagnostic.unknownModule("m")))
        #expect(summary(resolution) == summary(files.resolve("/m/a.scad")))
    }

    @Test func aFileFoundWhereNoneWasResolvesItAgain() {
        var missing = Self.library
        missing["/m/other.scad"] = nil
        let cache = UsedFileCache()
        _ = MemoryLoader(files: missing).resolve("/m/a.scad", cache: cache)
        _ = MemoryLoader(files: Self.library).resolve("/m/a.scad", cache: cache)
        #expect(cache.reuses == 0)
    }

    @Test func aResolutionCutShortByAUseCycleIsntCached() {
        let files = MemoryLoader(files: [
            "/m/d.scad": "use <a.scad>",
            "/m/a.scad": "use <b.scad>\nfunction fa() = fb();",
            "/m/b.scad": "use <a.scad>\nfunction fb() = fa();",
        ])
        let cache = UsedFileCache()
        _ = files.resolve("/m/d.scad", cache: cache)
        #expect(cache.resolution(of: SourceFileID(URL(filePath: "/m/a.scad"))) == nil)
        #expect(cache.resolution(of: SourceFileID(URL(filePath: "/m/b.scad"))) == nil)
    }
}
