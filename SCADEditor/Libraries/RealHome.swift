import Foundation

/// The user's real home folder. In the sandbox `HOME` and
/// `NSHomeDirectory()` are the app's container; the password database still
/// gives the real one.
nonisolated enum RealHome {

    static var url: URL {
        guard let entry = getpwuid(getuid()), let directory = entry.pointee.pw_dir else {
            return URL(filePath: NSHomeDirectory(), directoryHint: .isDirectory)
        }
        return URL(filePath: String(cString: directory), directoryHint: .isDirectory)
    }
}
