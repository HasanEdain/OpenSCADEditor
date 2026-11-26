import Foundation
import Synchronization

/// Each used file's resolution, kept across analyses, so a document using a
/// library resolves only itself while the library is unchanged. A used
/// file resolves in its own scope, so its resolution doesn't depend on the
/// document; whether it is still current depends only on its loads.
nonisolated final class UsedFileCache: Sendable {

    private struct State {
        var resolutions: [SourceFileID: UsedFileResolution] = [:]
        var reuses = 0
    }

    private let state = Mutex(State())

    func resolution(of file: SourceFileID) -> UsedFileResolution? {
        state.withLock { $0.resolutions[file] }
    }

    func store(_ resolution: UsedFileResolution) {
        state.withLock { $0.resolutions[resolution.file] = resolution }
    }

    /// Notes that a cached resolution was found current and reused.
    func noteReuse() {
        state.withLock { $0.reuses += 1 }
    }

    /// How many cached resolutions were reused: for tests.
    var reuses: Int { state.withLock { $0.reuses } }
}
