import Foundation

/// An OpenSCAD app bundle the user located, and the facts about it that
/// decide whether it can run.
nonisolated struct OpenSCADInstall: Sendable, Equatable {

    /// The extended attribute macOS sets on a downloaded app until it is
    /// cleared. A quarantined OpenSCAD can't be launched from the sandbox.
    static let quarantineAttribute = "com.apple.quarantine"

    /// The `.app` bundle, e.g. `/Applications/OpenSCAD.app`.
    let bundleURL: URL

    /// The command-line executable inside the bundle.
    var executableURL: URL {
        bundleURL.appending(path: "Contents/MacOS/OpenSCAD", directoryHint: .notDirectory)
    }

    /// Whether the executable exists and may be executed.
    var hasExecutable: Bool {
        FileManager.default.isExecutableFile(atPath: executableURL.path(percentEncoded: false))
    }

    /// Whether the bundle or its executable carries the quarantine attribute.
    var isQuarantined: Bool {
        Self.hasQuarantine(bundleURL) || Self.hasQuarantine(executableURL)
    }

    static func hasQuarantine(_ url: URL) -> Bool {
        getxattr(url.path(percentEncoded: false), quarantineAttribute, nil, 0, 0, 0) >= 0
    }
}
