import Foundation
import os

/// The text OpenSCAD renders for a document: the editor's text as it is,
/// unsaved, written to a temporary file, so every path the document gives
/// relative to its own folder is made absolute first; nothing else changes,
/// and no line moves, so OpenSCAD's line numbers are the document's.
/// A `use` or `include` is rewritten only when the file is beside the
/// document, OpenSCAD's first place to look; one found on the library path
/// is found the same from the copy. `import` and `surface` read only from
/// beside the file, so a relative literal path is always made absolute.
nonisolated enum RenderSource {

    /// Calls whose file argument is a path relative to the calling file.
    static let fileReaders: Set<String> = ["import", "surface"]

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "render")

    /// `text` with its relative paths made absolute from `document`'s folder;
    /// as it is for an unsaved document, which has no folder.
    static func text(_ text: String, document: URL?) -> String {
        guard let document else { return text }
        let source = SourceText(text)
        let folder = document.deletingLastPathComponent()
        let beside = LibraryResolver(searchPath: LibrarySearchPath(folders: []))
        var edits: [(range: SourceRange, text: String)] = []
        Parser.parse(source).root.walk { node in
            switch node.kind {
            case .useStatement, .includeStatement:
                if let edit = libraryPath(in: node, source: source, document: document, resolver: beside) { edits.append(edit) }
            case .moduleCall:
                if let edit = readerPath(in: node, source: source, folder: folder) { edits.append(edit) }
            default:
                break
            }
        }
        var bytes = source.bytes
        for edit in edits.sorted(by: { $0.range.start > $1.range.start }) {
            bytes.replaceSubrange(edit.range.start.utf8 ..< edit.range.end.utf8, with: Array(edit.text.utf8))
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// `<name>` as `</absolute/name>` when the file is beside the document.
    private static func libraryPath(in node: SyntaxNode, source: SourceText, document: URL,
                                    resolver: LibraryResolver) -> (range: SourceRange, text: String)? {
        guard let token = node.significantTokens.first(where: { $0.kind == .importPath }) else { return nil }
        let name = String(source.string(in: token.range).dropFirst().dropLast())
        guard !name.hasPrefix("/") else { return nil }
        let target: URL
        switch resolver.resolve(name, from: document) {
        case .found(let url), .needsAccess(let url, _): target = url
        case .missing: return nil
        }
        let path = target.path(percentEncoded: false)
        guard !path.contains(">") else {
            logger.notice("a used file's path holds '>', which a use can't write; left relative")
            return nil
        }
        return (token.range, "<\(path)>")
    }

    /// `import("part.stl")` or `surface(file = "map.dat")`: its literal path
    /// made absolute from `folder`.
    private static func readerPath(in node: SyntaxNode, source: SourceText, folder: URL) -> (range: SourceRange, text: String)? {
        guard let name = node.significantTokens.first, fileReaders.contains(source.string(in: name.range)),
              let arguments = node.nodes.first(where: { $0.kind == .argumentList }) else { return nil }
        // A named argument's own tokens are its name and `=`; a positional one has none.
        let all = arguments.nodes.filter { $0.kind == .argument }
        let named = all.first { argument in
            argument.significantTokens.first.map { source.string(in: $0.range) } == "file"
        }
        guard let argument = named ?? all.first(where: { $0.significantTokens.isEmpty }),
              let value = argument.nodes.last, value.kind == .literal,
              let token = value.significantTokens.first, token.kind == .string else { return nil }
        let path = StringLiteral.value(of: source.string(in: token.range))
        guard !path.isEmpty, !path.hasPrefix("/") else { return nil }
        let absolute = folder.appending(path: path).standardizedFileURL.path(percentEncoded: false)
        let escaped = absolute.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return (token.range, "\"\(escaped)\"")
    }
}
