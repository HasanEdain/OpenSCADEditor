import Foundation
import Testing
@testable import SCADEditor

@Suite("Lexer — tokens as OpenSCAD 2026.10.31 reads them")
struct LexerTests {

    /// The significant tokens' kinds and text, trivia left out.
    private func significant(_ text: String) -> [(TokenKind, String)] {
        let source = SourceText(text)
        return Lexer.tokens(in: source).filter { !$0.kind.isTrivia }.map { ($0.kind, source.string(in: $0.range)) }
    }

    private func kinds(_ text: String) -> [TokenKind] { significant(text).map(\.0) }

    // MARK: Lossless

    @Test func emptyTextHasNoTokens() {
        #expect(Lexer.tokens(in: SourceText("")).isEmpty)
    }

    @Test func everyFixtureIsRebuiltExactlyFromItsTokens() throws {
        let files = Fixture.allURLs
        #expect(files.count > 100)
        for file in files {
            let source = SourceText(try String(contentsOf: file, encoding: .utf8))
            let tokens = Lexer.tokens(in: source)
            #expect(tokens.map { source.string(in: $0.range) }.joined() == source.text, "\(file.lastPathComponent)")
            #expect(zip(tokens, tokens.dropFirst()).allSatisfy { $0.range.end == $1.range.start })
            let errors = tokens.filter(\.kind.isError).map { source.string(in: $0.range) }
            #expect(errors.isEmpty, "\(file.lastPathComponent): \(errors)")
        }
    }

    // MARK: Numbers and names

    @Test(arguments: ["1", "01", "1.5", "1.", ".5", "1e3", "1.5e-3", "2E+2", "0x10", "0xFF"])
    func readsANumber(_ text: String) {
        #expect(kinds(text) == [.number])
    }

    /// OpenSCAD reads each of these as one name (deprecated when it starts
    /// with a digit): the name is longer than any number at the same place.
    @Test(arguments: ["a_1", "2abc", "1e", "0x", "0Xff", "1e3e", "é", "aé", "intersection_for"])
    func readsAName(_ text: String) {
        #expect(kinds(text) == [.identifier])
    }

    @Test func splitsWhereOpenSCADDoes() {
        #expect(kinds("1.5.5") == [.number, .number])
        #expect(kinds(".e1") == [.symbol(.dot), .identifier])
        #expect(kinds("1e-") == [.identifier, .symbol(.minus)])
        #expect(kinds("a.b") == [.identifier, .symbol(.dot), .identifier])
    }

    @Test func readsSpecialVariables() {
        #expect(kinds("$fn $a $") == [.specialVariable, .specialVariable, .specialVariable])
    }

    @Test func reservedWordsAreKeywords() {
        for keyword in Keyword.allCases {
            #expect(kinds(keyword.rawValue) == [.keyword(keyword)])
        }
        #expect(kinds("modules echo_") == [.identifier, .identifier])
        // A prefix, a word of a keyword's length, one longer than any, and non-ASCII.
        #expect(kinds("mod echx functional écho") == [.identifier, .identifier, .identifier, .identifier])
    }

    @Test func anEmojiOutsideAStringStartsNoToken() {
        #expect(kinds("😀 = 1;") == [.unknown, .symbol(.assign), .number, .symbol(.semicolon)])
        #expect(significant("😀").first?.1 == "😀")
    }

    // MARK: Symbols

    @Test func twoCharacterSymbolsWin() {
        #expect(kinds("<= >= == != && || << >> < > = ! & | ~") == [
            .symbol(.lessOrEqual), .symbol(.greaterOrEqual), .symbol(.equal), .symbol(.notEqual),
            .symbol(.and), .symbol(.or), .symbol(.shiftLeft), .symbol(.shiftRight),
            .symbol(.less), .symbol(.greater), .symbol(.assign), .symbol(.bang),
            .symbol(.bitAnd), .symbol(.bitOr), .symbol(.bitNot),
        ])
    }

    @Test func aSymbolThatCouldStartATwoByteOneEndsTheFile() {
        #expect(kinds("a <") == [.identifier, .symbol(.less)])
        #expect(kinds("!") == [.symbol(.bang)])
    }

    @Test func everySymbolIsRead() {
        for symbol in Symbol.allCases {
            #expect(kinds(symbol.rawValue) == [.symbol(symbol)], "\(symbol.rawValue)")
        }
    }

    // MARK: Strings and comments

    @Test func aStringIsOneTokenWhateverItHolds() {
        #expect(significant(#""a \"b\" \\ \n é 😀 // not a comment""#).map(\.0) == [.string])
        #expect(kinds(#""\"" "\\""#) == [.string, .string])
    }

    @Test func commentsAreTrivia() {
        let tokens = Lexer.tokens(in: SourceText("a // line\nb /* block */ c")).map(\.kind)
        #expect(tokens == [.identifier, .whitespace, .lineComment, .whitespace, .identifier,
                           .whitespace, .blockComment, .whitespace, .identifier])
    }

    @Test func blockCommentsDontNest() {
        #expect(kinds("/* a /* b */ c */") == [.identifier, .symbol(.star), .symbol(.slash)])
    }

    @Test func aCommentSeparatesTokens() {
        #expect(kinds("1/**/2") == [.number, .number])
    }

    @Test func unterminatedStringsAndCommentsRunToTheEnd() {
        #expect(kinds("x = \"open") == [.identifier, .symbol(.assign), .unterminatedString])
        #expect(Lexer.tokens(in: SourceText("x /* open")).last?.kind == .unterminatedComment)
        #expect(kinds("\"ends in a backslash \\") == [.unterminatedString])
    }

    // MARK: use and include

    @Test func aPathAfterUseOrIncludeIsOneToken() {
        #expect(kinds("use <Library/Library.scad>") == [.keyword(.use), .importPath])
        #expect(kinds("include /* c */ <a b.scad>") == [.keyword(.include), .importPath])
    }

    @Test func lessThanElsewhereIsASymbol() {
        #expect(kinds("a < b") == [.identifier, .symbol(.less), .identifier])
        #expect(kinds("use <unclosed\n") == [.keyword(.use), .symbol(.less), .identifier])
    }
}
