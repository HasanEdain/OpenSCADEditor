import Foundation
import Testing
@testable import SCADEditor

/// The granted folders, kept as bookmarks across launches, in the app's
/// sandbox (its own container, which it may bookmark without a panel).
@Suite("Granted folders — remembered, listed and removed")
struct GrantedFolderStoreTests {

    private func scratch() throws -> (GrantedFolderStore, URL, UserDefaults) {
        let suite = "GrantedFolderStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appending(path: suite, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (GrantedFolderStore(defaults: defaults), folder, defaults)
    }

    @Test func aGrantedFolderIsRemembered() throws {
        let (store, folder, _) = try scratch()
        #expect(store.folders().isEmpty)
        try store.add(folder)
        #expect(store.folders().map(\.standardizedFileURL) == [folder.standardizedFileURL])
        // A second store over the same storage, as on the next launch, sees it.
        #expect(GrantedFolderStore(defaults: store.defaults).folders().count == 1)
    }

    @Test func aFolderInsideAGrantedOneAddsNothing() throws {
        let (store, folder, _) = try scratch()
        let inside = folder.appending(path: "inside", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        try store.add(folder)
        try store.add(inside)
        try store.add(folder)
        #expect(store.folders().count == 1)
    }

    @Test func aRemovedFolderIsForgotten() throws {
        let (store, folder, _) = try scratch()
        try store.add(folder)
        store.remove(folder)
        #expect(store.folders().isEmpty)
        store.remove(folder)
        #expect(store.folders().isEmpty)
    }

    @Test func aBookmarkThatNoLongerResolvesIsDropped() throws {
        let (store, _, defaults) = try scratch()
        defaults.set([Data("not a bookmark".utf8)], forKey: GrantedFolderStore.key)
        #expect(store.folders().isEmpty)
        #expect((defaults.array(forKey: GrantedFolderStore.key) as? [Data])?.isEmpty == true)
    }

    @Test func theSandboxTellsReadableFromMissing() throws {
        let (_, folder, _) = try scratch()
        let file = folder.appending(path: "here.scad")
        try Data("cube(1);".utf8).write(to: file)
        #expect(FileStatus.of(file) == .readable)
        #expect(FileStatus.of(folder.appending(path: "absent.scad")) == .missing)
    }
}
