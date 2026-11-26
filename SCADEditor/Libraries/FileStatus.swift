import Foundation

/// Whether the app can read a file: the sandbox shows that a file it may not
/// read exists (`stat` works, `open` fails with `EPERM`), so "needs access"
/// and "missing" can be told apart.
nonisolated enum FileStatus: Hashable, Sendable {
    case readable
    case needsAccess
    case missing

    /// The status of the file at `url`, by trying to open it.
    static func of(_ url: URL) -> FileStatus {
        let descriptor = open(url.path(percentEncoded: false), O_RDONLY)
        guard descriptor < 0 else {
            close(descriptor)
            return .readable
        }
        return FileStatus(openError: errno)
    }

    /// What a failed `open`'s `errno` means: no such file is `missing`,
    /// anything else (`EPERM` from the sandbox, `EACCES`) needs access.
    init(openError: Int32) {
        self = openError == ENOENT || openError == ENOTDIR ? .missing : .needsAccess
    }
}
