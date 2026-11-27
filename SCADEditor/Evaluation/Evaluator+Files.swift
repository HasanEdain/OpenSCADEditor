import Foundation

/// Evaluation across files, following scope resolution: an included file's
/// statements run where they are spliced; a used file's functions and
/// modules run in its own top-level scope, which sees its own variables;
/// code runs in the file it was written in, so its names, warnings and
/// errors are that file's.
nonisolated extension Evaluator {

    /// `nodes` with bare blocks opened up and each `include` replaced by its
    /// file's statements, as scope resolution splices them: the file it
    /// recorded for the `include`, refused when already being included.
    func expanded(_ nodes: [SyntaxNode]) -> [ScopedStatement] {
        var statements: [ScopedStatement] = []
        for node in nodes {
            switch node.kind {
            case .block:
                statements += expanded(node.nodes)
            case .includeStatement:
                guard let token = node.significantTokens.first(where: { $0.kind == .importPath }),
                      let file = includeTargets[at(token)], !includes.contains(file),
                      let tree = trees[file] else { continue }
                statements += inSource(tree.source, includes: includes + [file]) { expanded(tree.root.nodes) }
            default:
                statements.append(ScopedStatement(node: node, source: source, includes: includes))
            }
        }
        return statements
    }

    /// Runs `body` with `source` as the file whose code is running, and
    /// `includes` the files included around it. An error leaving it is
    /// marked as that file's, unless code deeper in already marked it.
    func inSource<T>(_ source: SourceText, includes: [SourceFileID], _ body: () throws -> T) rethrows -> T {
        let outer = (self.source, self.includes)
        (self.source, self.includes) = (source, includes)
        defer { (self.source, self.includes) = outer }
        do {
            return try body()
        } catch var error as EvaluationError {
            if error.file == nil { error.file = source.file }
            throw error
        }
    }

    /// Runs `body` in the file `statement` was written in.
    func inSource<T>(_ statement: ScopedStatement, _ body: () throws -> T) rethrows -> T {
        try inSource(statement.source, includes: statement.includes, body)
    }

    // MARK: Definitions in used files

    /// The function defined at `range`: in `frame`'s scopes, else in the
    /// used file whose top-level scope defines it.
    func function(for range: FileRange, in frame: EvaluationFrame) throws -> FunctionValue? {
        try frame.function(for: range) ?? usedFrame(defining: range)?.function(for: range)
    }

    func module(for range: FileRange, in frame: EvaluationFrame) throws -> ModuleValue? {
        try frame.module(for: range) ?? usedFrame(defining: range)?.module(for: range)
    }

    /// The top-level frame of the used file defining `range`, made the first
    /// time: its functions and modules defined and its assignments evaluated,
    /// in its own file. Its other statements don't run, as OpenSCAD runs
    /// none of a used file's.
    private func usedFrame(defining range: FileRange) throws -> EvaluationFrame? {
        guard let file = usedDefinitions[range] else { return nil }
        if let frame = usedFrames[file] { return frame }
        guard let tree = trees[file] else { return nil }
        let frame = EvaluationFrame(parent: nil)
        // Kept before it is filled, so its own assignments can call its functions.
        usedFrames[file] = frame
        try inSource(tree.source, includes: []) { try enter(expanded(tree.root.nodes), in: frame) }
        return frame
    }
}
