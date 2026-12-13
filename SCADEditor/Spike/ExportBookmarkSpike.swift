#if DEBUG
import AppKit
import Foundation

/// `spike-export-bookmark`: can the app, holding only a read-write
/// security-scoped bookmark to a file chosen in a save panel, replace that
/// file after a relaunch, and what happens once it was moved or deleted?
/// **Choose** asks where in a save panel, writes the file and keeps the
/// bookmark; **Write Again**, run after a relaunch, resolves it and tries
/// three ways to replace the file. Findings for `Spikes/ExportBookmark.md`.
enum ExportBookmarkSpike {

    static let chooseTitle = "Export Bookmark Spike: Choose…"
    static let writeTitle = "Export Bookmark Spike: Write Again"
    static let reportName = "ExportBookmark.txt"

    private static let bookmarkKey = "spike.exportBookmark"
    private static let passKey = "spike.exportBookmark.pass"

    /// Asks where, writes pass 1 there, and keeps a read-write bookmark to it.
    static func choose() -> [String] {
        let panel = NSSavePanel()
        panel.directoryURL = RealHome.url.appending(path: "Desktop/RelatedFileSpike", directoryHint: .isDirectory)
        panel.nameFieldStringValue = "box.stl"
        guard panel.runModal() == .OK, let url = panel.url else { return ["Choose: cancelled"] }
        UserDefaults.standard.set(1, forKey: passKey)
        var lines = ["Choose \(Date.now.formatted(.iso8601)): \(place(url))",
                     "Write through the panel's URL: " + outcome { try payload(1, "panel").write(to: url) }]
        do {
            let data = try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(data, forKey: bookmarkKey)
            lines.append("Read-write bookmark made: \(data.count) bytes, kept")
        } catch {
            lines.append("Read-write bookmark FAILED: \(error.localizedDescription)")
        }
        return lines
    }

    /// Resolves the bookmark and replaces the file in place, atomically, and by `replaceItemAt`.
    static func writeAgain() -> [String] {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return ["Write Again: no bookmark; run Choose first"] }
        let pass = UserDefaults.standard.integer(forKey: passKey) + 1
        UserDefaults.standard.set(pass, forKey: passKey)
        var lines = ["Write Again, pass \(pass), \(Date.now.formatted(.iso8601))"]
        var isStale = false
        let url: URL
        do {
            url = try URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &isStale)
        } catch {
            return lines + ["Resolve FAILED: \(error.localizedDescription)"]
        }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        lines.append("Resolved to \(place(url)); stale: \(isStale); scope opened: \(accessing); exists: "
                     + "\(FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))")
        lines.append(attempt("in place (Data.write, not atomic)", pass, url) { try $0.write(to: url) })
        lines.append(attempt("atomic (Data.write .atomic)", pass, url) { try $0.write(to: url, options: .atomic) })
        lines.append(attempt("replaceItemAt from the container", pass, url) { bytes in
            let temporary = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).stl")
            try bytes.write(to: temporary)
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temporary)
        })
        if isStale {
            lines.append("Stale bookmark made again: " + outcome {
                let fresh = try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
                UserDefaults.standard.set(fresh, forKey: bookmarkKey)
            })
        }
        return lines
    }

    /// One way of writing: whether it threw, whether the bytes read back, and the inode before and after.
    private static func attempt(_ method: String, _ pass: Int, _ url: URL, _ write: (Data) throws -> Void) -> String {
        let bytes = payload(pass, method), before = inode(of: url)
        let result = outcome { try write(bytes) }
        let readBack = (try? Data(contentsOf: url)) == bytes ? "reads back" : "does NOT read back"
        return "\(method): \(result), \(readBack); inode \(before.map(String.init) ?? "none") → \(inode(of: url).map(String.init) ?? "none")"
    }

    private static func payload(_ pass: Int, _ method: String) -> Data {
        Data("solid spike pass \(pass) \(method)\nendsolid\n".utf8)
    }

    /// The file and its folder's names, never the full path (it holds the user's name).
    private static func place(_ url: URL) -> String {
        "\(url.deletingLastPathComponent().lastPathComponent)/\(url.lastPathComponent)"
    }

    private static func inode(of url: URL) -> UInt64? {
        (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)))?[.systemFileNumber] as? UInt64
    }

    private static func outcome(_ body: () throws -> Void) -> String {
        do {
            try body()
            return "ok"
        } catch {
            return "FAILED: \(error.localizedDescription)"
        }
    }
}
#endif
