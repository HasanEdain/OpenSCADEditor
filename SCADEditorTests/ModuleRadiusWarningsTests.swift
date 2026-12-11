import Foundation
import Testing
@testable import SCADEditor

/// A radius beside a diameter, each answer OpenSCAD 2026.10.31's own
/// (`ModuleValueOracleTests` checks them all against it where it's installed).
struct ModuleRadiusWarningsTests {

    private static let ambiguous = "Cylinder parameters ambiguous"

    private static func lookup(_ set: [String: Value]) -> ModuleValueWarnings.Lookup {
        { set[$0] ?? .undef }
    }

    private static func ignoring(_ radius: String, _ diameter: String) -> String {
        "Ignoring radius variable \"\(radius)\" as diameter \"\(diameter)\" is defined too."
    }

    @Test(arguments: [
        (Value.number(2), true), (.number(.nan), true), (.number(.infinity), true), (.string("s"), false),
        (.bool(true), false), (.vector([.number(1)]), false), (.undef, false),
    ] as [(Value, Bool)])
    func onlyANumberCountsAsGiven(_ diameter: Value, _ warns: Bool) {
        let messages = ModuleValueWarnings.radius(Self.lookup(["r": .number(1), "d": diameter]))
        #expect(messages == (warns ? [Self.ignoring("r", "d")] : []))
    }

    @Test func aCylinderWarnsOfEachPairThenOfAmbiguity() {
        let all: [String: Value] = ["r": .number(1), "d": .number(2), "r1": .number(1), "d1": .number(2),
                                    "r2": .number(1), "d2": .number(2)]
        #expect(ModuleValueWarnings.cylinder(Self.lookup(all)) == [
            Self.ignoring("r", "d"), Self.ignoring("r1", "d1"), Self.ignoring("r2", "d2"), Self.ambiguous,
        ])
    }

    @Test func aCylindersEndsAloneArentAmbiguous() {
        #expect(ModuleValueWarnings.cylinder(Self.lookup(["r1": .number(1), "d2": .number(3)])).isEmpty)
        #expect(ModuleValueWarnings.cylinder(Self.lookup(["d": .number(1), "r2": .number(3)])) == [Self.ambiguous])
        #expect(ModuleValueWarnings.cylinder(Self.lookup(["r": .string("s"), "r1": .number(2)])).isEmpty)
    }

    @Test func offsetsRadiusWinsOverDelta() {
        #expect(ModuleValueWarnings.offset(Self.lookup(["r": .number(.nan), "delta": .number(1)]))
            == ["Ignoring \"delta\" argument as \"r\" is defined too."])
        #expect(ModuleValueWarnings.offset(Self.lookup(["r": .number(1), "delta": .string("s")])).isEmpty)
    }
}
