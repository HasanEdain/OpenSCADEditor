import Foundation

/// `include` and `use`, as OpenSCAD 2026.10.31 does them (checked by running
/// it; see ARCHITECTURE → Scope across files).
///
/// An `include` splices its file's statements into the statement list
/// holding it. OpenSCAD's include is textual, so the two differ only where
/// the text wouldn't be a statement list (`if (c) include <x>`).
nonisolated extension ScopeResolver {

    /// One statement to resolve, in the file it was written in.
    struct Statement {
        let node: SyntaxNode
        let source: SourceText
        let includes: [SourceFileID]
    }

    /// A `<name>` looked for from one file.
    struct LoadKey: Hashable {
        let name: String
        let file: SourceFileID
    }

    enum Loaded {
        case tree(SyntaxTree)
        case unavailable(FileReference.Status)
    }

    /// What a used file adds to the file using it.
    struct UsedFile {
        let functions: [String: FileRange]
        let modules: [String: FileRange]
    }

    // MARK: Include

    /// `nodes` with bare blocks opened up (they make no scope) and each
    /// `include` replaced by its file's statements. A file already being
    /// included around the `include` is refused, so a file including itself
    /// is included once more, then not.
    mutating func expanded(_ nodes: [SyntaxNode]) -> [Statement] {
        var statements: [Statement] = []
        for node in nodes {
            switch node.kind {
            case .block:
                statements += expanded(node.nodes)
            case .includeStatement:
                guard let (name, token) = importName(node) else { continue }
                switch load(name) {
                case .tree(let tree) where includes.contains(tree.source.file):
                    record(.include, name, token, .refused)
                case .tree(let tree):
                    record(.include, name, token, .loaded(tree.source.file))
                    let outer = (source, includes)
                    (source, includes) = (tree.source, includes + [tree.source.file])
                    statements += expanded(tree.root.nodes)
                    (source, includes) = outer
                case .unavailable(let status):
                    record(.include, name, token, status)
                }
            default:
                statements.append(Statement(node: node, source: source, includes: includes))
            }
        }
        return statements
    }

    // MARK: Use

    /// Adds a used file's functions and modules to `frame`, after its own.
    /// A used file's own uses don't come along; a file used while it is
    /// being resolved (the document using itself) adds nothing.
    mutating func use(_ statement: SyntaxNode, in frame: ScopeFrame) {
        guard let (name, token) = importName(statement) else { return }
        switch load(name) {
        case .tree(let tree):
            record(.use, name, token, .loaded(tree.source.file))
            guard let used = usedFile(tree) else { return }
            frame.usedFunctions.merge(used.functions) { $1 }
            frame.usedModules.merge(used.modules) { $1 }
        case .unavailable(let status):
            record(.use, name, token, status)
        }
    }

    /// Resolves a used file in its own top-level scope, once.
    private mutating func usedFile(_ tree: SyntaxTree) -> UsedFile? {
        let file = tree.source.file
        if let known = usedFiles[file] { return known }
        guard !resolving.contains(file) else { return nil }
        resolving.insert(file)
        let outer = (source, includes, inUsedFile)
        (source, includes, inUsedFile) = (tree.source, [], true)
        let root = ScopeFrame(parent: nil)
        resolveStatements(tree.root.nodes, in: root)
        (source, includes, inUsedFile) = outer
        resolving.remove(file)
        let used = UsedFile(functions: root.functions, modules: root.modules)
        usedFiles[file] = used
        return used
    }

    // MARK: Loading

    /// The file `name` leads to from the current file, read and parsed once.
    private mutating func load(_ name: String) -> Loaded {
        guard let loader else { return .unavailable(.notLoaded) }
        let key = LoadKey(name: name, file: source.file)
        if let known = loads[key] { return known }
        let loaded: Loaded
        switch loader.load(name, from: source.file) {
        case .loaded(let text):
            let tree = trees[text.file] ?? Parser.parse(text)
            trees[text.file] = tree
            loaded = .tree(tree)
        case .needsAccess(let url, let folder):
            loaded = .unavailable(.needsAccess(url, suggesting: folder))
        case .missing:
            loaded = .unavailable(.missing)
        }
        loads[key] = loaded
        return loaded
    }

    private mutating func record(_ kind: FileReference.Kind, _ name: String, _ token: Token,
                                 _ status: FileReference.Status) {
        references.append(FileReference(kind: kind, name: name, location: at(token), status: status))
    }

    /// A `use` or `include` statement's file name, without its `<` and `>`,
    /// and its token.
    private func importName(_ statement: SyntaxNode) -> (String, Token)? {
        guard let token = statement.significantTokens.first(where: { $0.kind == .importPath }) else { return nil }
        return (String(text(token).dropFirst().dropLast()), token)
    }
}
