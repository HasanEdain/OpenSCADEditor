import Foundation
import Testing
@testable import SCADEditor

/// The typed parameters' branches, each answer OpenSCAD 2026.10.31's own
/// (`ModuleValueOracleTests` checks them all against it where it's installed).
struct ModuleTypedWarningsTests {

    private static func lookup(_ set: [String: Value]) -> ModuleValueWarnings.Lookup {
        { set[$0] ?? .undef }
    }

    @Test(arguments: [
        (Value.undef, nil), (.string("s"), nil),
        (.number(1), "text(..., font=1) Invalid type: expected string, found number"),
        (.bool(true), "text(..., font=true) Invalid type: expected string, found bool"),
    ] as [(Value, String?)])
    func aTypeCheckPassesUndefAndItsType(_ value: Value, _ expected: String?) {
        #expect(ModuleValueWarnings.typeCheck("text", "font", value, .string) == expected)
    }

    @Test func textReadsItsParametersInItsOwnOrder() {
        let messages = ModuleValueWarnings.text(Self.lookup(["text": .number(1), "size": .string("x")]))
        #expect(messages == [
            "text(..., size=\"x\") Invalid type: expected number, found string",
            "text(..., text=1) Invalid type: expected string, found number",
        ])
    }

    @Test func aSphereStyleIsOneItKnowsWrittenAsGiven() {
        #expect(ModuleValueWarnings.sphereStyle(.string("octa")).isEmpty)
        #expect(ModuleValueWarnings.sphereStyle(.string("a\"b"))
            == ["sphere(style=\"a\"b\") is not \"orig\" or \"octa\", using \"orig\""])
        #expect(ModuleValueWarnings.sphereStyle(.number(1))
            == ["(..., style=1) Invalid type: expected string, found number"])
    }

    @Test func linearExtrudeWarnsInItsReadingOrder() {
        let messages = ModuleValueWarnings.linearExtrude(Self.lookup([
            "segments": .number(.nan), "slices": .string("x"), "scale": .vector([.number(1), .number(.infinity)]),
            "height": .number(1), "h": .number(2), "v": .number(1),
        ]))
        #expect(messages == [
            "v when specified should be a 3d vector",
            "Specified both \"height\" and \"h\"",
            "linear_extrude(..., scale=[1, inf]) could not be converted",
            "linear_extrude(..., slices=\"x\") Invalid type: expected number, found string",
            "linear_extrude(..., segments=nan) argument cannot be infinite or nan",
        ])
    }

    @Test func heightWinsOverHUnlessUndef() {
        #expect(ModuleValueWarnings.linearExtrude(Self.lookup(["height": .number(1), "h": .string("x")]))
            == ["Specified both \"height\" and \"h\""])
        #expect(ModuleValueWarnings.linearExtrude(Self.lookup(["h": .number(.nan)]))
            == ["height when specified should be a number"])
    }

    @Test func rotateExtrudeWarnsOfBothAnglesUnlessOneIsUndef() {
        #expect(ModuleValueWarnings.rotateExtrude(Self.lookup(["angle": .string("s"), "a": .number(90)]))
            == ["Specified both \"angle\" and \"a\""])
        #expect(ModuleValueWarnings.rotateExtrude(Self.lookup(["a": .number(90)])).isEmpty)
    }
}
