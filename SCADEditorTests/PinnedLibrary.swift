import Foundation

/// A library the parser is checked against, as `Tools/libraries.txt` pins it,
/// and where `Tools/fetch-libraries.sh` puts it.
struct PinnedLibrary: Sendable, CustomStringConvertible {

    /// The repo, from this file's compile-time path.
    static let repo = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    static let fetchScript = "Tools/fetch-libraries.sh"

    /// Every pinned library; empty if the list can't be read.
    static let all: [PinnedLibrary] = {
        let list = repo.appending(path: "Tools/libraries.txt")
        guard let text = try? String(contentsOf: list, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ")
            guard !line.hasPrefix("#"), fields.count == 3 else { return nil }
            return PinnedLibrary(name: String(fields[0]), commit: String(fields[2]))
        }
    }()

    /// Whether every pinned library is fetched, at its pin.
    static var allFetched: Bool {
        !all.isEmpty && all.allSatisfy(\.isAtPin)
    }

    let name: String
    let commit: String

    var description: String { name }

    var folder: URL {
        Self.repo.appending(path: "Libraries/\(name)", directoryHint: .isDirectory)
    }

    /// Whether the fetched copy is at the pinned commit (a detached HEAD).
    var isAtPin: Bool {
        let head = folder.appending(path: ".git/HEAD")
        guard let text = try? String(contentsOf: head, encoding: .utf8) else { return false }
        return text.trimmingCharacters(in: .whitespacesAndNewlines) == commit
    }

    /// Every `.scad` file in the library, by path below its folder.
    var scadFiles: [(path: String, url: URL)] {
        let prefix = folder.path(percentEncoded: false)
        let urls = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "scad" } ?? []
        return urls.map { (String($0.path(percentEncoded: false).dropFirst(prefix.count)), $0) }
            .sorted { $0.path < $1.path }
    }
}
