import Foundation

/// A name that can be used at a place, and the definition it would mean there.
nonisolated struct VisibleName: Hashable, Sendable {
    let name: String
    let namespace: Namespace
    let binding: FileRange
}
