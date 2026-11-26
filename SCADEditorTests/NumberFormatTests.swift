import Foundation
import Testing
@testable import SCADEditor

/// Numbers and values written as OpenSCAD 2026.10.31 echoes them.
@Suite("Number format — six digits, half up, OpenSCAD's exponents")
struct NumberFormatTests {

    @Test(arguments: writesNumbersCases)
    func writesNumbers(_ value: Double, _ expected: String) {
        #expect(NumberFormat.string(value) == expected)
    }

    @Test func writesValuesAsEchoDoes() {
        #expect(Evaluate.echoed("[1, 2.5, \"a\", true, undef]") == "[1, 2.5, \"a\", true, undef]")
        #expect(Evaluate.echoed("[0:3]") == "[0 : 1 : 3]")
        #expect(Evaluate.echoed("\"q\\\"q\"") == "\"q\"q\"")
        #expect(Evaluate.echoed("function(x, y = 2) x + y") == "function(x, y = 2) (x + y)")
        #expect(Evaluate.echoed("str([1, \"a\"], \"b\", 1 / 3)") == "\"[1, \"a\"]b0.333333\"")
    }

    @Test(arguments: readsStringEscapesCases)
    func readsStringEscapes(_ literal: String, _ expected: String) {
        #expect(StringLiteral.value(of: literal) == expected)
    }

    @Test func readsNumberLiterals() {
        #expect(NumberLiteral.value(of: "0x10") == 16)
        #expect(NumberLiteral.value(of: "1.") == 1)
        #expect(NumberLiteral.value(of: ".5") == 0.5)
        #expect(NumberLiteral.value(of: "1E3") == 1000)
        #expect(NumberLiteral.value(of: "0x") == nil)
    }

    // MARK: Cases

    static let writesNumbersCases: [(Double, String)] = [
        (1.0 / 3, "0.333333"), (2.0 / 3, "0.666667"), (1e20, "1e+20"), (1e-7, "1e-7"), (1e-6, "1e-6"),
        (1.5e-6, "1.5e-6"), (0.00001, "0.00001"), (0.000025, "0.000025"), (0.0001, "0.0001"),
        (0.000123456789, "0.000123457"), (100000, "100000"), (123456, "123456"), (1234567, "1.23457e+6"),
        (1e6, "1e+6"), (999999.5, "1e+6"), (100000.5, "100001"), (123456.5, "123457"),
        (0.1234565, "0.123456"), (0.1 + 0.2, "0.3"), (-0.0, "0"), (0, "0"), (-1.5, "-1.5"),
        (.infinity, "inf"), (-.infinity, "-inf"), (.nan, "nan"), (-1e-310, "-1e-310"), (1e301, "1e+301"),
        (20261031, "2.0261e+7"), (12345678, "1.23457e+7"),
    ]

    static let readsStringEscapesCases: [(String, String)] = [
        ("\"a\\tb\"", "a\tb"), ("\"q\\\"q\"", "q\"q"), ("\"\\\\\"", "\\"), ("\"\\x41\"", "A"),
        ("\"\\u00e9\"", "é"), ("\"\\U01F600\"", "😀"), ("\"\\x00|\\u0000|\\ud800|\\U110000\"", " | | | "),
        ("\"\\q\\a\"", "qa"), ("\"\\x80\"", "x80"), ("\"\\x4|\"", "x4|"), ("\"\\u12|\"", "u12|"),
        ("\"\\x7F\"", "\u{7F}"), ("\"\\r\\n\"", "\r\n"), ("\"\\'\"", "'"), ("\"\"", ""), ("\"é😀\"", "é😀"),
    ]
}
