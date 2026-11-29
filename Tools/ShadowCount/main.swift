import Foundation

/// Counts the variable shadows scope resolution finds (`ScopeResolution.shadows()`)
/// in every `.scad` file under the folders given, by the inner binding's kind
/// and whether its own value reads the name it hides; built by
/// `Tools/shadow-count.sh` from the app's own sources (`spike-shadow-count`).
/// Each file is resolved alone, without the files it uses or includes.
@main
struct ShadowCount {

    /// How many examples of each kind are printed.
    static let examplesPerKind = 4

    static func main() {
        let folders = CommandLine.arguments.dropFirst()
        guard !folders.isEmpty else {
            print("usage: shadow-count <folder>…")
            exit(1)
        }
        var files = 0, filesWithShadows = 0, total = 0
        var counts: [String: Int] = [:]
        var filesByKind: [String: Set<String>] = [:]
        var examples: [String: [String]] = [:]
        for folder in folders {
            let root = URL(filePath: folder)
            for file in scadFiles(under: root) {
                guard let text = try? String(contentsOf: file, encoding: .utf8) else {
                    print("unreadable: \(file.lastPathComponent)")
                    continue
                }
                files += 1
                let source = SourceText(text)
                let shadows = ScopeResolution(Parser.parse(source)).shadows()
                if !shadows.isEmpty { filesWithShadows += 1 }
                let shown = file.path.replacingOccurrences(of: root.path + "/", with: "")
                for shadow in shadows {
                    total += 1
                    let kind = "\(shadow.inner.kind)" + (shadow.readsOuter ? ", reads outer" : "")
                    counts[kind, default: 0] += 1
                    filesByKind[kind, default: []].insert(file.path)
                    if examples[kind, default: []].count < examplesPerKind {
                        let line = lineNumber(of: shadow.inner.nameRange.start.utf8, in: text)
                        examples[kind, default: []].append("\(shown):\(line) \(shadow.inner.name)")
                    }
                }
            }
        }
        print("\(files) files, \(filesWithShadows) with shadows, \(total) shadows")
        for (kind, count) in counts.sorted(by: { $0.value > $1.value }) {
            print("  \(kind): \(count) in \(filesByKind[kind]?.count ?? 0) files")
            for example in examples[kind] ?? [] { print("      \(example)") }
        }
    }

    private static func scadFiles(under root: URL) -> [URL] {
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return [] }
        return walker.compactMap { $0 as? URL }.filter { $0.pathExtension == "scad" }.sorted { $0.path < $1.path }
    }

    /// The 1-based line holding UTF-8 offset `offset`.
    private static func lineNumber(of offset: Int, in text: String) -> Int {
        text.utf8.prefix(offset).reduce(1) { $1 == UInt8(ascii: "\n") ? $0 + 1 : $0 }
    }
}
