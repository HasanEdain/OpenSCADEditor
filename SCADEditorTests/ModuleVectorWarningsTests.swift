import Foundation
import Testing
@testable import SCADEditor

/// The vector conversions' branches, each answer OpenSCAD 2026.10.31's own
/// (`ModuleValueOracleTests` checks them all against it where it's installed).
struct ModuleVectorWarningsTests {

    private static let nan = Value.number(.nan)
    private static let inf = Value.number(.infinity)

    private static func vector(_ elements: Value...) -> Value { .vector(elements) }

    private static func messages(_ module: String, _ arguments: [String: Value]) -> [String] {
        ModuleValueWarnings.messages(module: module, value: { arguments[$0] ?? .undef }) {
            BuiltinNames.specialDefaults[$0] ?? .undef
        }
    }

    @Test func aSizeIsAnyNumberOrExactlyItsCountOfNumbers() {
        #expect(Self.messages("cube", [:]).isEmpty)
        #expect(Self.messages("cube", ["size": Self.inf]).isEmpty)
        #expect(Self.messages("cube", ["size": Self.vector(.number(1), .number(2), Self.nan)]).isEmpty)
        #expect(Self.messages("cube", ["size": .bool(true)])
            == ["Unable to convert cube(size=true, ...) parameter to a number or a vec3 of numbers"])
        #expect(Self.messages("square", ["size": Self.vector(.number(1), .string("a"))])
            == ["Unable to convert square(size=[1, \"a\"], ...) parameter to a number or a vec2 of numbers"])
    }

    @Test func twoElementsAlwaysConvertAndTranslateWantsThemFinite() {
        let unreadable = Self.vector(Self.nan, .string("a"))
        #expect(Self.messages("translate", ["v": unreadable]).isEmpty)
        #expect(Self.messages("translate", ["v": Self.vector(.number(1), Self.nan)])
            == ["Unable to convert translate([1, nan]) parameter to a vec3 or vec2 of numbers"])
        #expect(Self.messages("mirror", ["v": Self.vector(.number(1), Self.inf, .number(3))]).isEmpty)
        #expect(Self.messages("mirror", [:]) == ["Unable to convert mirror(undef) parameter to a vec3 or vec2 of numbers"])
        #expect(Self.messages("scale", ["v": Self.nan]).isEmpty)
        #expect(Self.messages("scale", ["v": Self.vector(.bool(true), .number(1), .number(1))])
            == ["Unable to convert scale([true, 1, 1]) parameter to a number or a vec3 or vec2 of numbers"])
    }

    @Test func rotateNamesWhatFailed() {
        let axis = Self.vector(.number(0), .number(0), .number(1))
        #expect(Self.messages("rotate", ["a": .number(1), "v": axis]).isEmpty)
        #expect(Self.messages("rotate", ["a": Self.vector(.number(1), .number(2)), "v": .number(5)])
            == ["When parameter a is supplied as vector, v is ignored rotate(a=[1, 2], v=5)"])
        #expect(Self.messages("rotate", ["a": Self.vector(.number(1), Self.inf)])
            == ["Problem converting rotate(a=[1, inf]) parameter"])
        #expect(Self.messages("rotate", ["a": .number(1), "v": .bool(true)])
            == ["Problem converting rotate(..., v=true) parameter"])
        #expect(Self.messages("rotate", [:]) == ["Problem converting rotate(a=undef) parameter"])
        #expect(Self.messages("rotate", ["a": Self.inf, "v": .number(2)])
            == ["Problem converting rotate(a=inf, v=2) parameter"])
    }

    @Test func anOriginIsExactlyTwoFiniteNumbers() {
        #expect(Self.messages(ExperimentalBuiltins.importName, [:]).isEmpty)
        #expect(Self.messages(ExperimentalBuiltins.importName, ["origin": Self.vector(.number(1), .number(2))]).isEmpty)
        #expect(Self.messages(ExperimentalBuiltins.importName, ["origin": Self.vector(.number(1), Self.inf)])
            == ["Unable to convert import(..., origin=[1, inf]) parameter to vec2"])
    }
}
