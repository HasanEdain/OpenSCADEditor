import Foundation
import Testing
@testable import SCADEditor

/// The JSON reader against what OpenSCAD 2026.10.31's `import()` gives for
/// the same text (each answer checked by running it).
struct JSONValueReaderTests {

    /// `text` read and echoed as OpenSCAD echoes it; `nil` if it fails.
    private static func echoed(_ text: String) -> String? {
        try? JSONValueReader.value(of: Data(text.utf8)).echoed
    }

    private static func reason(_ data: Data) -> String? {
        do {
            _ = try JSONValueReader.value(of: data)
            return nil
        } catch {
            return error.reason
        }
    }

    @Test(arguments: [
        ("true", "true"), ("false", "false"), ("null", "undef"),
        ("42", "42"), ("-0.015", "-0.015"), ("-1.5E-2", "-0.015"), ("1e5", "100000"),
        ("12345678901234567890", "1.23457e+19"), ("1e-400", "0"),
        ("\"str\"", "\"str\""), ("\"é😀\"", "\"é😀\""), ("\"\\/\"", "\"/\""),
        ("\"\\ud83d\\ude00\"", "\"😀\""), ("\"\\u00e9\"", "\"é\""),
        ("[]", "[]"), ("[[[]]]", "[[[]]]"), ("[1, \"a\", null]", "[1, \"a\", undef]"),
        ("{}", "{ }"), ("{\"x\": {\"k\": false}}", "{ x = { k = false; }; }"),
    ])
    func valuesReadAsOpenSCADs(_ text: String, _ expected: String) {
        #expect(Self.echoed(text) == expected)
    }

    @Test func keysComeInByteOrder() {
        #expect(Self.echoed(#"{"é": 3, "a": 1, "_": 2, "Z": 1, "2": 5, "10": 4}"#)
                == "{ 10 = 4; 2 = 5; Z = 1; _ = 2; a = 1; é = 3; }")
    }

    @Test func aRepeatedKeyTakesItsLastValue() {
        #expect(Self.echoed(#"{"x": 1, "x": 2}"#) == "{ x = 2; }")
    }

    @Test(arguments: [("{\"x\":1} ]", "{ x = 1; }"), ("{\"x\":1} {\"y\":2}", "{ x = 1; }"),
                      ("01", "0"), (" \n 7 ", "7"), ("\"a\"b", "\"a\""), ("\u{FEFF}{\"x\":1}", "{ x = 1; }")])
    func theFirstValueIsReadAndTheRestIgnored(_ text: String, _ expected: String) {
        #expect(Self.echoed(text) == expected)
    }

    @Test(arguments: ["", " \n", "-", "1.", ".5", "1e", "[1 2]", "[1,]", "{\"x\":1,}", "tru", "nul",
                      "{\"a\" 1}", "{a: 1}", "// c\n1", "\"\\x\"", "\"open", "[", "1e400", "-1e400",
                      "\"\\ud800\"", "\"\\ud800\\u0041\"", "\"\\udc00\"", "\"\\u12\"", "\"a\nb\""])
    func malformedTextFails(_ text: String) {
        #expect(Self.reason(Data(text.utf8)) != nil)
    }

    @Test func invalidUTF8Fails() {
        #expect(Self.reason(Data([0xFF])) != nil)
        #expect(Self.reason(Data([0x22, 0xC3, 0x22])) != nil)
    }

    @Test func reasonsSayWhatWentWrong() {
        #expect(Self.reason(Data()) == "the file is empty")
        #expect(Self.reason(Data("1e400".utf8)) == "number overflow parsing '1e400'")
        #expect(Self.reason(Data("[1 2]".utf8)) == "unexpected '2' at byte 4; expected ',' or ']'")
        #expect(Self.reason(Data("[".utf8)) == "unexpected end of file; expected a value")
        #expect(Self.reason(Data("\"a\nb\"".utf8)) == "control character U+000A at byte 3 must be escaped")
    }

    @Test func nestingPastTheLimitFailsWithoutExhaustingTheStack() {
        let depth = JSONValueReader.maximumDepth
        // Read, not echoed: printing recurses, and a test thread's stack is small.
        let deepest = String(repeating: "[", count: depth) + String(repeating: "]", count: depth)
        #expect(Self.reason(Data(deepest.utf8)) == nil)
        #expect(Self.reason(Data(String(repeating: "[", count: depth + 1).utf8))?.hasPrefix("nested deeper") == true)
        #expect(Self.reason(Data(String(repeating: "[", count: 100_000).utf8))?.hasPrefix("nested deeper") == true)
    }
}
