import Foundation
import Testing
@testable import SCADEditor

/// A model's remembered export (`ExportedFile`, `ExportedFileStore`): the
/// file stands for the destination only while its bookmark resolves to the
/// path it was chosen at, and each model keeps its own.
@Suite("Export STL — the remembered file")
struct ExportedFileTests {

    private let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "ExportedFile-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func file(_ name: String) throws -> URL {
        let url = folder.appending(path: name)
        try Data("solid".utf8).write(to: url)
        return url
    }

    private func store() throws -> ExportedFileStore {
        ExportedFileStore(defaults: try #require(UserDefaults(suiteName: "ExportedFileTests.\(UUID().uuidString)")))
    }

    @Test func aFileStillWhereItWasChosenIsTheDestination() throws {
        let url = try file("box.stl")
        let remembered = try ExportedFile.remembering(url)
        #expect(remembered.destination()?.standardizedFileURL == url.standardizedFileURL)
    }

    @Test func aFileReplacedAtItsPathIsStillTheDestination() throws {
        let url = try file("box.stl")
        let remembered = try ExportedFile.remembering(url)
        // What every export does: the bookmark turns stale, the path stays.
        try Data("solid again".utf8).write(to: url, options: .atomic)
        #expect(remembered.destination()?.standardizedFileURL == url.standardizedFileURL)
    }

    @Test func aMovedFileIsNoLongerTheDestination() throws {
        let url = try file("box.stl")
        let remembered = try ExportedFile.remembering(url)
        let moved = folder.appending(path: "moved", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: moved, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: url, to: moved.appending(path: "box.stl"))
        #expect(remembered.destination() == nil)
    }

    @Test func aDeletedFileIsNoLongerTheDestination() throws {
        let url = try file("box.stl")
        let remembered = try ExportedFile.remembering(url)
        try FileManager.default.removeItem(at: url)
        #expect(remembered.destination() == nil)
    }

    @Test func aBookmarkResolvingElsewhereIsNotTheDestination() {
        let remembered = ExportedFile(bookmark: Data(), path: "/Models/box.stl")
        #expect(remembered.destination { _ in URL(filePath: "/Models/box.stl") } == URL(filePath: "/Models/box.stl"))
        #expect(remembered.destination { _ in URL(filePath: "/Users/me/.Trash/box.stl") } == nil)
        #expect(remembered.destination { _ in throw CocoaError(.fileNoSuchFile) } == nil)
    }

    @Test func eachModelRemembersItsOwnFileAcrossLaunches() throws {
        let store = try store()
        let box = URL(filePath: "/Models/box.scad"), lid = URL(filePath: "/Models/lid.scad")
        #expect(store.file(for: box) == nil)
        let boxFile = ExportedFile(bookmark: Data([1]), path: "/Models/box.stl")
        let lidFile = ExportedFile(bookmark: Data([2]), path: "/Prints/lid.stl")
        store.remember(boxFile, for: box)
        store.remember(lidFile, for: lid)
        // A second store over the same storage, as on the next launch, sees both.
        let next = ExportedFileStore(defaults: store.defaults)
        #expect(next.file(for: box) == boxFile)
        #expect(next.file(for: lid) == lidFile)
    }

    @Test func rememberingAgainReplacesAndForgettingAsksAgain() throws {
        let store = try store()
        let box = URL(filePath: "/Models/box.scad")
        store.remember(ExportedFile(bookmark: Data([1]), path: "/Models/box.stl"), for: box)
        let again = ExportedFile(bookmark: Data([3]), path: "/Prints/box.stl")
        store.remember(again, for: box)
        #expect(store.file(for: box) == again)
        store.forget(box)
        #expect(store.file(for: box) == nil)
    }

    @Test func unreadableStorageAsksAgainRatherThanFailing() throws {
        let store = try store()
        store.defaults.set(Data("not json".utf8), forKey: ExportedFileStore.key)
        #expect(store.file(for: URL(filePath: "/Models/box.scad")) == nil)
    }
}
