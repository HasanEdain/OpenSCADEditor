import Foundation
import Testing
@testable import SCADEditor

/// `color`'s branches, each answer OpenSCAD 2026.10.31's own
/// (`ModuleValueOracleTests` checks them all against it where it's installed).
struct ModuleColourWarningsTests {

    private static func component(_ shown: String) -> String {
        "color() expects numbers between 0.0 and 1.0. Value of \(shown) is out of range"
    }

    @Test(arguments: [
        ("red", true), ("RebeccaPurple", true), ("transparent", true), (" red", false), ("lightgoldenrod", false),
        ("#f00", true), ("#F00F", true), ("#ff0000", true), ("#ff000080", true), ("#", false), ("#ff", false),
        ("#fffff", false), ("#gg0000", false), ("#ＦＦＦ", false), ("ff0000", false), ("", false),
    ])
    func aNameInAnyCaseOrAHexCodeParses(_ text: String, _ parses: Bool) {
        #expect(ModuleValueWarnings.parsesAsColour(text) == parses)
    }

    @Test func anUnparsedColourIsWrittenRaw() {
        #expect(ModuleValueWarnings.colour(c: .string("a\"b"), alpha: .undef) == ["Unable to parse color \"a\"b\""])
    }

    @Test(arguments: [
        (1.0, nil), (0.0, nil), (-0.0, nil), (.nan, nil), (1 + 1e-9, nil), (-1e-46, nil),
        (1.25, "1.2"), (1.35, "1.4"), (-1e-9, "-0.0"), (123_456_789, "123456792.0"), (.infinity, "inf"),
        (-.infinity, "-inf"),
    ] as [(Double, String?)])
    func aComponentIsCheckedAndWrittenAsAFloat(_ number: Double, _ shown: String?) {
        let messages = ModuleValueWarnings.colour(c: .vector([.number(number)]), alpha: .undef)
        #expect(messages == (shown.map { [Self.component($0)] } ?? []))
    }

    @Test func onlyTheFirstFourNumbersAreComponents() {
        let c = Value.vector([.number(2), .bool(true), .string("a"), .number(3), .number(4), .number(5)])
        #expect(ModuleValueWarnings.colour(c: c, alpha: .undef) == [Self.component("2.0"), Self.component("3.0")])
    }

    @Test func alphaComesLastAndOnlyANumberIsChecked() {
        #expect(ModuleValueWarnings.colour(c: .string("nosuch"), alpha: .number(2)) == [
            "Unable to parse color \"nosuch\"",
            "color() expects alpha between 0.0 and 1.0. Value of 2.0 is out of range",
        ])
        #expect(ModuleValueWarnings.colour(c: .string("red"), alpha: .string("s")).isEmpty)
    }
}
