import Foundation

/// Where one file of a running batch is.
nonisolated enum BatchFileState: Equatable, Sendable {
    case waiting
    case rendering
    case finished(BatchFileOutcome)
}
