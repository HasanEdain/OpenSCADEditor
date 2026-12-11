import Foundation
import Testing
@testable import SCADEditor

/// When onboarding shows at launch, and which rows it marks new.
struct OnboardingSeenTests {

    private let all = Set(PermissionRow.allCases.map(\.rawValue))

    /// A store of its own, empty, so no test sees another's or the app's.
    private func store() -> OnboardingSeen {
        let suite = "test.onboarding.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return OnboardingSeen(defaults: defaults)
    }

    @Test func firstLaunchShowsWithNoRowMarkedNew() {
        #expect(OnboardingSeen.shouldShow(seen: []))
        #expect(OnboardingSeen.newRows(seen: []).isEmpty)
    }

    @Test func everyRowSeenHidesIt() {
        #expect(!OnboardingSeen.shouldShow(seen: all))
        #expect(OnboardingSeen.newRows(seen: all).isEmpty)
    }

    @Test func aRowAddedSinceShowsItMarkedNew() {
        let seen = all.subtracting([PermissionRow.openSCADFeatures.rawValue])
        #expect(OnboardingSeen.shouldShow(seen: seen))
        #expect(OnboardingSeen.newRows(seen: seen) == [.openSCADFeatures])
    }

    @Test func rowsNoLongerListedDontCount() {
        #expect(!OnboardingSeen.shouldShow(seen: all.union(["retired-row"])))
        #expect(OnboardingSeen.shouldShow(seen: ["retired-row"]))
        #expect(OnboardingSeen.newRows(seen: ["retired-row"]) == PermissionRow.allCases)
    }

    @Test func markingAllSeenStoresEveryRowAndKeepsOthers() {
        let seen = store()
        #expect(seen.shouldShow)
        seen.defaults.set(["retired-row"], forKey: OnboardingSeen.key)
        seen.markAllSeen()
        #expect(!seen.shouldShow)
        #expect(seen.newRows.isEmpty)
        #expect(seen.seen == all.union(["retired-row"]))
    }

    @Test func rawValuesNeverChange() {
        // Stored in the seen list: renaming one would show onboarding again.
        #expect(PermissionRow.allCases.map(\.rawValue)
                == ["openscad", "folders", "openscad-library", "openscad-features"])
    }
}
