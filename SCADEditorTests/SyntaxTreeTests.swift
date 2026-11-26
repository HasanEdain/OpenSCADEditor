import Foundation
import Testing
@testable import SCADEditor

@Suite("SyntaxTree — the lossless generic tree")
struct SyntaxTreeTests {

    private func tokens(_ text: String) -> (SourceText, [SyntaxElement]) {
        let source = SourceText(text)
        return (source, Lexer.tokens(in: source).map(SyntaxElement.token))
    }

    @Test func anEmptyFileIsAMissingRootThatIsStillLossless() {
        let tree = SyntaxTree.flat(SourceText(""))
        #expect(tree.root.isMissing)
        #expect(tree.root.range == SourceRange(emptyAt: SourceOffset(utf8: 0)))
        #expect(tree.isLossless)
    }

    @Test func everyFixtureReprintsExactlyFromAFlatTree() throws {
        let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Fixtures")
        let files = try #require(FileManager.default.enumerator(at: fixtures, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "scad" }
        for file in files {
            let tree = SyntaxTree.flat(SourceText(try String(contentsOf: file, encoding: .utf8)))
            #expect(tree.isLossless, "\(file.lastPathComponent)")
        }
    }

    @Test func aNestedTreeReprintsAndCoversItsChildren() throws {
        // x = 1 + 2;  →  assignment(x, =, binary(1, +, 2), ;)
        let (source, elements) = tokens("x = 1 + 2;")
        let binary = try #require(SyntaxNode(kind: .binary, children: Array(elements[4 ... 8])))
        let assignment = try #require(SyntaxNode(kind: .assignment,
                                                  children: Array(elements[0 ... 3]) + [.node(binary)] + [elements[9]]))
        let root = try #require(SyntaxNode(kind: .sourceFile, children: [.node(assignment)]))
        let tree = SyntaxTree(source: source, root: root)
        #expect(tree.isLossless)
        #expect(source.string(in: binary.range) == "1 + 2")
        #expect(assignment.nodes.map(\.kind) == [.binary])
        #expect(binary.significantTokens.map { source.string(in: $0.range) } == ["1", "+", "2"])
    }

    @Test func childrenWithAGapAreRefused() {
        let (_, elements) = tokens("a b")
        #expect(SyntaxNode(kind: .error, children: [elements[0], elements[2]]) == nil)
    }

    @Test func childrenOutOfOrderAreRefused() {
        let (_, elements) = tokens("a b")
        #expect(SyntaxNode(kind: .error, children: [elements[2], elements[1], elements[0]]) == nil)
    }

    @Test func aNodeNeedsAChildUnlessItIsMissing() {
        #expect(SyntaxNode(kind: .block, children: []) == nil)
        let missing = SyntaxNode(missing: .literal, at: SourceOffset(utf8: 4))
        #expect(missing.isMissing)
        #expect(missing.range.isEmpty)
        #expect(missing.tokens.isEmpty)
    }

    @Test func aMissingNodeTakesItsPlaceBetweenTokens() throws {
        // x = ;  →  assignment(x, =, <missing expression>, ;)
        let (source, elements) = tokens("x = ;")
        let gap = SyntaxElement.node(SyntaxNode(missing: .literal, at: elements[3].range.end))
        // Misplaced, it would leave a gap, and the node refuses it.
        let misplaced = SyntaxElement.node(SyntaxNode(missing: .literal, at: elements[3].range.start))
        #expect(SyntaxNode(kind: .assignment, children: Array(elements[0 ... 3]) + [misplaced, elements[4]]) == nil)
        let assignment = try #require(SyntaxNode(kind: .assignment, children: Array(elements[0 ... 3]) + [gap, elements[4]]))
        #expect(SyntaxTree(source: source, root: assignment).isLossless)
    }

    @Test func findsTheInnermostNodeAtAnOffset() throws {
        let (source, elements) = tokens("x = 1 + 2;")
        let binary = try #require(SyntaxNode(kind: .binary, children: Array(elements[4 ... 8])))
        let assignment = try #require(SyntaxNode(kind: .assignment,
                                                  children: Array(elements[0 ... 3]) + [.node(binary), elements[9]]))
        #expect(assignment.innermost(containing: SourceOffset(utf8: 0))?.kind == .assignment)
        #expect(assignment.innermost(containing: SourceOffset(utf8: 6))?.kind == .binary)
        #expect(assignment.innermost(containing: SourceOffset(utf8: 9))?.kind == .assignment)
        #expect(assignment.innermost(containing: source.end) == nil)
        #expect(assignment.innermost(containing: SourceOffset(utf8: -1)) == nil)
    }

    @Test func walkVisitsParentsBeforeChildren() throws {
        let (_, elements) = tokens("a b")
        let inner = try #require(SyntaxNode(kind: .name, children: [elements[2]]))
        let outer = try #require(SyntaxNode(kind: .block, children: [elements[0], elements[1], .node(inner)]))
        var visited: [SyntaxKind] = []
        outer.walk { visited.append($0.kind) }
        #expect(visited == [.block, .name])
    }
}
