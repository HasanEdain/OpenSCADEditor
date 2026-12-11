import Foundation

/// A file a render reached for and OpenSCAD couldn't read for want of a
/// grant (an `import()`, a `surface()`), with the folder whose grant would
/// cover it. Found in what OpenSCAD printed, since the path may be computed
/// as the model runs (`import(kitDocument)`), so the source can't name it.
nonisolated struct UnreadFile: Hashable, Sendable {
    let file: URL
    let folder: URL

    /// What the status line says.
    var message: String {
        "Can't read \(file.lastPathComponent) without access to “\(folder.lastPathComponent)”"
    }

    /// How OpenSCAD 2026.10.31 says it couldn't read a file, each with the
    /// path quoted (checked by running it on unreadable files):
    /// `import()` of JSON, of a mesh (STL, OFF, 3MF…), of SVG or DXF, and
    /// `surface()`. A missing file gets the same words.
    private static let failures = [
        /Could not read file '([^']+)'/,
        /Can't open import file '([^']+)'/,
        /Can't open file '([^']+)'/,
        /The file '([^']+)' couldn't be opened/,
    ]

    /// Whether `line` is OpenSCAD saying it couldn't read a file.
    static func isReadFailure(_ line: some StringProtocol) -> Bool {
        let text = String(line)
        return failures.contains { text.firstMatch(of: $0) != nil }
    }

    /// Each file `output` says OpenSCAD couldn't read that exists but needs
    /// access, once each, in the order printed; the folder suggested is the
    /// lowest holding it and the `document` (its own folder while unsaved).
    static func found(in output: String, document: URL?,
                      status: (URL) -> FileStatus = FileStatus.of) -> [UnreadFile] {
        var seen: Set<URL> = []
        var unread: [UnreadFile] = []
        for line in output.split(whereSeparator: \.isNewline) {
            let text = String(line)
            guard let path = failures.lazy.compactMap({ text.firstMatch(of: $0)?.1 }).first else { continue }
            let file = URL(filePath: String(path)).standardizedFileURL
            guard seen.insert(file).inserted, status(file) == .needsAccess else { continue }
            let folder = document.map {
                LibraryResolver.commonFolder($0.deletingLastPathComponent(), file)
            } ?? file.deletingLastPathComponent()
            unread.append(UnreadFile(file: file, folder: folder))
        }
        return unread
    }
}
