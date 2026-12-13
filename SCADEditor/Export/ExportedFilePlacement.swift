import Foundation

/// Puts a finished render in its place: swapped in with `replaceItemAt`
/// over a file already there, so the old one stays whole until the new one
/// is complete, or moved in where there is none. The caller holds access
/// to `destination` (a save panel's file, or a bookmark's scope opened).
nonisolated enum ExportedFilePlacement {

    static func place(_ rendered: URL, at destination: URL) throws {
        if FileManager.default.fileExists(atPath: destination.path(percentEncoded: false)) {
            _ = try FileManager.default.replaceItemAt(destination, withItemAt: rendered)
        } else {
            try FileManager.default.moveItem(at: rendered, to: destination)
        }
    }
}
