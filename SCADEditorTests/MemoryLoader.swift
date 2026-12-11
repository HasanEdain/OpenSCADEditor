import Foundation
@testable import SCADEditor

/// Files held in memory, by absolute path, found beside the file naming
/// them (or where an absolute name says), as `FileSourceLoader` finds files
/// on disk with no search path. A path in `locked` needs access. A file's
/// version is its size at a fixed date, so changing a file's text changes
/// its version, as long as the size changes too.
struct MemoryLoader: SourceLoader {

    let files: [String: String]
    var locked: Set<String> = []

    func load(_ name: String, from file: SourceFileID) -> LoadedSource {
        let folder = file.path.map { URL(filePath: $0).deletingLastPathComponent() } ?? URL(filePath: "/")
        let url = (name.hasPrefix("/") ? URL(filePath: name) : folder.appending(path: name)).standardizedFileURL
        let path = url.path(percentEncoded: false)
        if locked.contains(path) { return .needsAccess(url, suggesting: url.deletingLastPathComponent()) }
        guard let text = files[path] else { return .missing }
        let version = FileVersion(modified: .distantPast, size: text.utf8.count)
        return .loaded(LoadedFile(tree: Parser.parse(SourceText(text, file: SourceFileID(url))), version: version))
    }

    func contents(of url: URL) -> FileContents {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        if locked.contains(path) { return .needsAccess }
        return files[path].map { .read(Data($0.utf8)) } ?? .missing
    }

    /// The document at `path`, resolved with these files.
    func resolve(_ path: String, cache: UsedFileCache? = nil) -> ScopeResolution {
        ScopeResolution(Parser.parse(SourceText(files[path] ?? "", file: SourceFileID(URL(filePath: path)))),
                        loader: self, cache: cache)
    }

    /// Its warnings as `file:line: message`, the file named from the document.
    func warnings(_ path: String) -> [String] {
        let document = SourceFileID(URL(filePath: path))
        return resolve(path).warnings().map { "\($0.file.path(from: document)):\($0.line): \($0.message)" }
    }
}
