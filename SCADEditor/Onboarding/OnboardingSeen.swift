import Foundation

/// Which permission rows the user has seen in onboarding, kept in the app's
/// key-value storage. Onboarding shows at launch while any row is unseen:
/// on the first launch, every row; after a release adding one, that row,
/// marked new.
nonisolated struct OnboardingSeen {

    /// Where the seen rows are kept; its suffix versions what is stored.
    static let key = "onboarding.seenPermissions.v1"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var seen: Set<String> {
        Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    /// Whether onboarding shows at launch.
    var shouldShow: Bool { Self.shouldShow(seen: seen) }

    /// The rows to mark new: none on a first launch, where all are.
    var newRows: [PermissionRow] { Self.newRows(seen: seen) }

    /// Records every row as seen, keeping any a later release's no longer lists.
    func markAllSeen() {
        defaults.set(seen.union(PermissionRow.allCases.map(\.rawValue)).sorted(), forKey: Self.key)
    }

    static func shouldShow(seen: Set<String>) -> Bool {
        PermissionRow.allCases.contains { !seen.contains($0.rawValue) }
    }

    static func newRows(seen: Set<String>) -> [PermissionRow] {
        guard !seen.isEmpty else { return [] }
        return PermissionRow.allCases.filter { !seen.contains($0.rawValue) }
    }
}
