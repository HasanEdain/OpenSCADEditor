import Foundation

/// A file's own definitions, from its parse tree, in file order: its
/// top-level modules, functions and variables, and the modules and
/// functions defined inside a module, one level deeper each. Bare `{ }`
/// blocks make no scope, so what is in one counts as being outside it.
/// What a `use` or `include` brings in isn't listed.
nonisolated enum DocumentSymbols {

    static func symbols(in tree: SyntaxTree) -> [DocumentSymbol] {
        var symbols: [DocumentSymbol] = []
        collect(ScopeResolver.statements(in: tree.root.nodes), depth: 0, source: tree.source, into: &symbols)
        return symbols
    }

    private static func collect(_ statements: [SyntaxNode], depth: Int, source: SourceText, into symbols: inout [DocumentSymbol]) {
        for statement in statements {
            let tokens = statement.significantTokens
            switch statement.kind {
            case .moduleDefinition, .functionDefinition:
                guard tokens.count >= 2, tokens[1].kind == .identifier else { continue }
                let isModule = statement.kind == .moduleDefinition
                symbols.append(DocumentSymbol(name: source.string(in: tokens[1].range), kind: isModule ? .module : .function,
                                              depth: depth, nameRange: tokens[1].range, range: statement.range))
                if isModule, let body = statement.nodes.last, body.kind != .parameterList {
                    let inside = body.kind == .block ? ScopeResolver.statements(in: body.nodes) : [body]
                    collect(inside, depth: depth + 1, source: source, into: &symbols)
                }
            case .assignment where depth == 0:
                guard let name = tokens.first else { continue }
                symbols.append(DocumentSymbol(name: source.string(in: name.range), kind: .variable, depth: 0,
                                              nameRange: name.range, range: statement.range))
            default:
                continue
            }
        }
    }

    /// The innermost of `symbols` whose definition holds `offset`, its end included.
    static func innermost(at offset: SourceOffset, in symbols: [DocumentSymbol]) -> DocumentSymbol? {
        symbols.filter { $0.range.start <= offset && offset <= $0.range.end }.max { $0.depth < $1.depth }
    }
}
