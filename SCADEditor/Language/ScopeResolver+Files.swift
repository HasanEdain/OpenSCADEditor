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

    enum Loaded {
        case file(LoadedFile)
        case unavailable(FileReference.Status)

        var outcome: LoadOutcome {
            switch self {
            case .file(let file): .file(file.tree.source.file, file.version)
            case .unavailable(let status): .unavailable(status)
            }
        }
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
                case .file(let loaded) where includes.contains(loaded.tree.source.file):
                    record(.include, name, token, .refused)
                case .file(let loaded):
                    let tree = loaded.tree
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
        case .file(let loaded):
            record(.use, name, token, .loaded(loaded.tree.source.file))
            guard let used = usedFile(loaded.tree) else { return }
            frame.usedFunctions.merge(used.functions) { $1 }
            frame.usedModules.merge(used.modules) { $1 }
        case .unavailable(let status):
            record(.use, name, token, status)
        }
    }

    // MARK: Loading

    /// The file `name` leads to from the current file.
    private mutating func load(_ name: String) -> Loaded {
        load(LoadKey(name: name, file: source.file))
    }

    /// What `key` leads to, read once per resolution, and noted as a load
    /// this resolution depends on.
    mutating func load(_ key: LoadKey) -> Loaded {
        let loaded: Loaded
        if let known = loads[key] {
            loaded = known
        } else if let loader {
            switch loader.load(key.name, from: key.file) {
            case .loaded(let file):
                trees[file.tree.source.file] = trees[file.tree.source.file] ?? file.tree
                loaded = .file(file)
            case .needsAccess(let url, let folder):
                loaded = .unavailable(.needsAccess(url, suggesting: folder))
            case .missing:
                loaded = .unavailable(.missing)
            }
        } else {
            loaded = .unavailable(.notLoaded)
        }
        loads[key] = loaded
        loadOutcomes[key] = loaded.outcome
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
