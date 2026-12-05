import CoreGraphics
import Foundation
import os

/// The editor windows' saved frames, kept in the app's key-value storage as
/// versioned JSON under `storageKey`: each file's last frame, by path, the
/// most recent first and at most `maximumFiles` of them, and the last frame
/// any editor window had, for a new window when none is open. The last
/// frame is kept on every move, not only on close, as quitting closes no
/// window the app hears of.
nonisolated struct EditorFrames: Codable, Equatable {

    static let storageKey = "editor.frames.v1"
    static let schemaVersion = 1
    /// How many files' frames are kept; the least recently moved go first.
    static let maximumFiles = 200

    struct Entry: Codable, Equatable {
        let path: String
        let frame: CGRect
    }

    private(set) var schemaVersion = Self.schemaVersion
    /// The most recently placed first.
    private(set) var files: [Entry] = []
    private(set) var last: CGRect?

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "windows")

    /// The saved frame of the file at `path`.
    func frame(forPath path: String) -> CGRect? {
        files.first { $0.path == path }?.frame
    }

    /// Remembers `frame` as the last editor window's and, for a saved file, as its own.
    mutating func remember(_ frame: CGRect, forPath path: String?) {
        last = frame
        guard let path else { return }
        files.removeAll { $0.path == path }
        files.insert(Entry(path: path, frame: frame), at: 0)
        if files.count > Self.maximumFiles { files.removeLast(files.count - Self.maximumFiles) }
    }

    /// The saved frames, or none when nothing is saved or what is saved
    /// can't be read (logged).
    static func load(from defaults: UserDefaults) -> EditorFrames {
        guard let data = defaults.data(forKey: storageKey) else { return EditorFrames() }
        do {
            let frames = try JSONDecoder().decode(EditorFrames.self, from: data)
            guard frames.schemaVersion == schemaVersion else {
                logger.error("saved editor window frames have schema \(frames.schemaVersion, privacy: .public); starting afresh")
                return EditorFrames()
            }
            return frames
        } catch {
            logger.error("saved editor window frames can't be read (\(error.localizedDescription, privacy: .public)); starting afresh")
            return EditorFrames()
        }
    }

    func save(to defaults: UserDefaults) {
        do {
            defaults.set(try JSONEncoder().encode(self), forKey: Self.storageKey)
        } catch {
            Self.logger.error("editor window frames can't be saved: \(error.localizedDescription, privacy: .public)")
        }
    }
}
