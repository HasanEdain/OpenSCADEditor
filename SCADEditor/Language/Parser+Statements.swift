import Foundation

/// Files, blocks, definitions, assignments and `use`/`include`.
nonisolated extension Parser {

    /// Parses a whole file. Every token ends up in the tree, so it is always
    /// lossless, whatever the source holds.
    static func parse(_ source: SourceText) -> SyntaxTree {
        var parser = Parser(source: source)
        var children = parser.statements(until: nil)
        children += parser.trivia()
        let root = SyntaxNode(kind: .sourceFile, children: children)
            ?? SyntaxNode(missing: .sourceFile, at: SourceOffset(utf8: 0))
        return SyntaxTree(source: source, root: root)
    }

    /// Statements up to `close` (not consumed) or the end of the file. A
    /// statement that consumes nothing is skipped token by token, and a run of
    /// skipped tokens becomes one `error` node, so the loop always moves on
    /// and one bad stretch is one problem.
    mutating func statements(until close: Symbol?) -> [SyntaxElement] {
        var children: [SyntaxElement] = []
        var skipped: [SyntaxElement] = []
        while let next = peek(), close.map({ next != .symbol($0) }) ?? true {
            let leading = trivia()
            let before = position
            let statement = statement(atFileLevel: close == nil)
            if position == before {
                // Nothing parsed: skip one token into the current bad stretch.
                if skipped.isEmpty { children += leading } else { skipped += leading }
                skipped += bump()
                continue
            }
            if !skipped.isEmpty {
                children.append(node(.error, skipped))
                skipped = []
            }
            children += leading
            children.append(statement)
        }
        if !skipped.isEmpty { children.append(node(.error, skipped)) }
        return children
    }

    /// One statement. `use` is one only at the file's own level, as in
    /// OpenSCAD 2026.10.31 (inside any block, a bare one included, or as a
    /// statement's child, it is a syntax error); `include` is a child, so
    /// it is one anywhere.
    mutating func statement(atFileLevel: Bool = false) -> SyntaxElement {
        switch peek() {
        case .keyword(.module):
            return moduleDefinition()
        case .keyword(.function) where peek(1) == .identifier:
            return functionDefinition()
        case .keyword(.use) where atFileLevel:
            return fileStatement(.useStatement)
        case .identifier where peek(1) == .symbol(.assign):
            return assignment()
        case .specialVariable where peek(1) == .symbol(.assign):
            return assignment()
        default:
            return child()
        }
    }

    /// `use <path>` or `include <path>`.
    mutating func fileStatement(_ kind: SyntaxKind) -> SyntaxElement {
        let keyword = bump()
        let path = peek() == .importPath ? bump() : [.node(SyntaxNode(missing: .error, at: offset))]
        return node(kind, keyword + path)
    }

    /// `{ statements }`.
    mutating func block() -> SyntaxElement {
        let children = bump() + statements(until: .closeBrace)
        return node(.block, children + expect(.closeBrace))
    }

    /// `name = expression;`
    mutating func assignment() -> SyntaxElement {
        var children = bump() + bump() + trivia()
        children.append(expression())
        return node(.assignment, children + expect(.semicolon))
    }

    /// `module name(parameters) body`. As in OpenSCAD 2026.10.31, the body is
    /// any statement but `use` (an assignment or another definition too,
    /// where an `if`'s or a call's child may only be a call or a block), and
    /// at the end of the file it may be left off, an empty module
    /// (`ModuleWithoutBody.scad`): nothing else may end without its body
    /// (`if (x)`, `function f() =`), nor a module inside braces, where a `}`
    /// follows.
    mutating func moduleDefinition() -> SyntaxElement {
        var children = bump()
        children += peek() == .identifier ? bump() : [.node(SyntaxNode(missing: .error, at: offset))]
        children += trivia()
        children.append(parameterList())
        children += trivia()
        if peek() != nil { children.append(statement()) }
        return node(.moduleDefinition, children)
    }

    /// `function name(parameters) = expression;`
    mutating func functionDefinition() -> SyntaxElement {
        var children = bump() + bump() + trivia()
        children.append(parameterList())
        children += expect(.assign) + trivia()
        children.append(expression())
        return node(.functionDefinition, children + expect(.semicolon))
    }
}
