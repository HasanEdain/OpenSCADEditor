import Foundation
import os

/// A recursive-descent parser over the lexer's tokens, building the lossless
/// tree. Every token, trivia included, ends up in exactly one node.
///
/// Trivia rule: a parse function starts at a significant token; whoever calls
/// it first takes the trivia before that token into its own children. So a
/// node's range starts at its first real token, and trivia after its last
/// token belongs to its parent.
nonisolated struct Parser {

    let source: SourceText
    let tokens: [Token]
    /// The index of the next token to consume.
    private(set) var position = 0

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "parser")

    init(source: SourceText) {
        self.source = source
        tokens = Lexer.tokens(in: source)
    }

    /// Parses `source` as one expression. Anything after it is kept in an
    /// `error` node, so the tree stays lossless.
    static func parseExpression(_ source: SourceText) -> SyntaxTree {
        var parser = Parser(source: source)
        var children = parser.trivia()
        children.append(parser.expression())
        children += parser.rest()
        let root = SyntaxNode(kind: .sourceFile, children: children)
            ?? SyntaxNode(missing: .sourceFile, at: SourceOffset(utf8: 0))
        return SyntaxTree(source: source, root: root)
    }

    // MARK: Looking ahead

    /// The kind of the `ahead`-th significant token from here (0 is the next
    /// one), skipping trivia; `nil` past the end.
    func peek(_ ahead: Int = 0) -> TokenKind? {
        var seen = 0
        for token in tokens[position...] where !token.kind.isTrivia {
            if seen == ahead { return token.kind }
            seen += 1
        }
        return nil
    }

    func at(_ symbol: Symbol) -> Bool { peek() == .symbol(symbol) }
    func at(_ keyword: Keyword) -> Bool { peek() == .keyword(keyword) }

    /// Where the next token starts, or the end of the source.
    var offset: SourceOffset {
        position < tokens.count ? tokens[position].range.start : source.end
    }

    // MARK: Consuming

    /// The trivia tokens from here, consumed.
    mutating func trivia() -> [SyntaxElement] {
        var taken: [SyntaxElement] = []
        while position < tokens.count, tokens[position].kind.isTrivia {
            taken.append(.token(tokens[position]))
            position += 1
        }
        return taken
    }

    /// The trivia from here and the significant token after it, consumed.
    mutating func bump() -> [SyntaxElement] {
        var taken = trivia()
        if position < tokens.count {
            taken.append(.token(tokens[position]))
            position += 1
        }
        return taken
    }

    /// `symbol` with the trivia before it if it comes next; otherwise a
    /// missing `error` node where it should have been, consuming nothing.
    mutating func expect(_ symbol: Symbol) -> [SyntaxElement] {
        at(symbol) ? bump() : [.node(SyntaxNode(missing: .error, at: offset))]
    }

    /// Everything left: trailing trivia as is, and an `error` node holding
    /// the rest from the first significant token on.
    mutating func rest() -> [SyntaxElement] {
        var taken = trivia()
        guard position < tokens.count else { return taken }
        let remaining = tokens[position...].map(SyntaxElement.token)
        position = tokens.count
        taken.append(node(.error, remaining))
        return taken
    }

    /// A node of `kind` over `children`. Children are built in order, so they
    /// are always contiguous; if that were ever broken, the failure is logged
    /// and the losslessness tests catch it.
    func node(_ kind: SyntaxKind, _ children: [SyntaxElement]) -> SyntaxElement {
        if let built = SyntaxNode(kind: kind, children: children) { return .node(built) }
        if !children.isEmpty {
            Self.logger.error("non-contiguous children for \(String(describing: kind), privacy: .public)")
        }
        return .node(SyntaxNode(missing: kind, at: children.first?.range.start ?? offset))
    }
}
