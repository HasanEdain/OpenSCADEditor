import Foundation
import Testing
@testable import SCADEditor

/// The grant of OpenSCAD's preferences file, read once as the app launches.
/// A file in the app's own container stands in for it: the app may
/// bookmark that without a panel.
@MainActor
@Suite("OpenSCAD features — read through the saved grant")
struct OpenSCADFeatureAccessTests {

    private func scratch(_ contents: Data) throws -> BookmarkStore {
        let suite = "OpenSCADFeatureAccessTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let file = FileManager.default.temporaryDirectory.appending(path: "\(suite).plist")
        try contents.write(to: file)
        let store = BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: defaults)
        try store.save(file)
        return store
    }

    @Test func withNoGrantNothingIsRead() throws {
        let defaults = try #require(UserDefaults(suiteName: "OpenSCADFeatureAccessTests.\(UUID().uuidString)"))
        let access = OpenSCADFeatureAccess(store: BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: defaults))
        #expect(access.status == .notGranted)
        #expect(access.status.enabled.isEmpty)
    }

    @Test func aSavedGrantIsReadAtLaunch() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: ["feature.import-function": true],
                                                      format: .binary, options: 0)
        let access = OpenSCADFeatureAccess(store: try scratch(data))
        #expect(access.status == .read(OpenSCADFeatures(enabled: ["import-function"])))
        #expect(access.status.enabled == ["import-function"])
    }

    @Test func anUnreadableFileSaysSoAndEnablesNothing() throws {
        let access = OpenSCADFeatureAccess(store: try scratch(Data("garbage".utf8)))
        guard case .unreadable = access.status else {
            Issue.record("expected unreadable, got \(access.status)")
            return
        }
        #expect(access.status.enabled.isEmpty)
    }

    @Test func withNoGrantARenderAsksUntilDeclined() throws {
        let defaults = try #require(UserDefaults(suiteName: "OpenSCADFeatureAccessTests.\(UUID().uuidString)"))
        let store = BookmarkStore(key: BookmarkStore.openSCADPreferencesKey, defaults: defaults)
        let access = OpenSCADFeatureAccess(store: store)
        #expect(access.shouldAsk)
        access.decline()
        #expect(!access.shouldAsk)
        // Not Now holds on the next launch too.
        #expect(!OpenSCADFeatureAccess(store: store).shouldAsk)
    }

    @Test func withAGrantARenderNeverAsks() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: ["feature.roof": false], format: .binary, options: 0)
        let access = OpenSCADFeatureAccess(store: try scratch(data))
        #expect(access.status.isRead)
        #expect(!access.shouldAsk)
    }

    @Test func forgettingTheGrantForgetsTheFeatures() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: ["feature.roof": true], format: .binary, options: 0)
        let store = try scratch(data)
        let access = OpenSCADFeatureAccess(store: store)
        access.forget()
        #expect(access.status == .notGranted)
        // The next launch finds no grant either.
        #expect(OpenSCADFeatureAccess(store: store).status == .notGranted)
    }
}
