import Foundation

/// What a rename that changes meaning does (`RenamePlan.splitting`): the
/// lines of the uses that come to mean another value, and the line of the
/// assignment whose value they come to mean.
nonisolated struct MeaningChange: Equatable, Sendable {
    let lines: [Int]
    let valueLine: Int

    /// What the rename field says of it: "Lines 2, 3 and 4 will use the value from line 1".
    var message: String {
        guard let last = lines.last else { return "No use changes; the earlier assignments take the new name" }
        let listed = lines.count == 1 ? "Line \(last)"
            : "Lines " + lines.dropLast().map(String.init).joined(separator: ", ") + " and \(last)"
        return "\(listed) will use the value from line \(valueLine)"
    }
}
