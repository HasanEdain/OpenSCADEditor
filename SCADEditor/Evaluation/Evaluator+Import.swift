import Foundation

/// `import()` as a function, under `import-function`: a JSON file's value,
/// as OpenSCAD 2026.10.31 gives it (checked by running it). Its parameters
/// are `file` and `type`; a relative `file` is found beside the file
/// holding the call, never on the library path. The format is `type` when
/// that is a string (only `"json"`, exactly), otherwise the extension in
/// any case. Each failure is `undef` with OpenSCAD's warning on the call's
/// line; the wording after `Failed to parse file '…':` is the reader's own.
nonisolated extension Evaluator {

    static let importParameters = ["file", "type"]
    static let jsonFormat = "json"

    func importFile(_ list: SyntaxNode?, in frame: EvaluationFrame, at range: SourceRange) throws -> Value {
        let (positional, named) = try arguments(list, in: frame)
        warnAboutArguments(positional: positional.count, named: named.map(\.name),
                           parameters: Self.importParameters, at: range)
        func argument(_ position: Int) -> Value {
            named.last { $0.name == Self.importParameters[position] }?.value ?? positional[safe: position] ?? .undef
        }
        let name = if case .string(let text) = argument(0) { text } else { "" }
        if case .string(let type) = argument(1) {
            guard type == Self.jsonFormat else {
                warn("Unsupported file type '\(type)' while trying to import '\(name)'", at: range)
                return .undef
            }
        } else {
            let fileExtension = URL(filePath: name).pathExtension.lowercased()
            guard !fileExtension.isEmpty else {
                warn("No file extension or type while trying to import '\(name)'", at: range)
                return .undef
            }
            guard fileExtension == Self.jsonFormat else {
                warn("Unsupported file extension '.\(fileExtension)' while trying to import '\(name)'", at: range)
                return .undef
            }
        }
        return readJSON(name, at: range)
    }

    /// The JSON file `name` names from the file being run.
    private func readJSON(_ name: String, at range: SourceRange) -> Value {
        guard !name.isEmpty, let url = importedURL(name) else {
            warn("Could not read file '\(name)'", at: range)
            return .undef
        }
        let path = url.path(percentEncoded: false)
        switch loader?.contents(of: url) ?? .missing {
        case .read(let data):
            do {
                return try JSONValueReader.value(of: data)
            } catch {
                warn("Failed to parse file '\(path)': \(error.reason)", at: range)
                return .undef
            }
        case .needsAccess:
            unreadImports.append(UnreadImport(name: name, file: url, location: FileRange(file: source.file, range: range)))
            warn("Could not read file '\(path)'", at: range)
            return .undef
        case .missing:
            warn("Could not read file '\(path)'", at: range)
            return .undef
        }
    }

    /// Where `name` leads from the file being run; `nil` when it is
    /// relative and that file is unsaved, so has no folder.
    private func importedURL(_ name: String) -> URL? {
        if name.hasPrefix("/") { return URL(filePath: name).standardizedFileURL }
        guard let path = source.file.path else { return nil }
        return URL(filePath: path).deletingLastPathComponent().appending(path: name).standardizedFileURL
    }
}
