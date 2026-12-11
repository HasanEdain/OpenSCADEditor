import Foundation
import Testing
@testable import SCADEditor

/// The facet variables' branches, each answer OpenSCAD 2026.10.31's own
/// (`ModuleValueOracleTests` checks them all against it where it's installed).
struct ModuleFacetWarningsTests {

    private static let negative = "$fn negative - setting to 0"
    private static let size = "$fs too small - clamping to 0.010000"
    private static let angle = "$fa too small - clamping to 0.010000"

    private static func facets(_ set: [String: Value]) -> [String] {
        ModuleValueWarnings.facets { set[$0] ?? BuiltinNames.specialDefaults[$0] ?? .undef }
    }

    @Test func openSCADsDefaultsSayNothing() {
        #expect(Self.facets([:]).isEmpty)
    }

    @Test(arguments: [
        (Value.number(-0.5), [negative]), (.number(-.infinity), [negative]), (.number(0), []), (.number(.nan), []),
        (.string("s"), []), (.undef, []),
    ] as [(Value, [String])])
    func fnWarnsOnlyWhenANegativeNumber(_ fn: Value, _ expected: [String]) {
        #expect(Self.facets(["$fn": fn]) == expected)
    }

    @Test(arguments: [
        (Value.number(0.00999), true), (.number(0.01), false), (.number(.nan), false), (.number(.infinity), false),
        (.string("s"), true), (.undef, true),
    ] as [(Value, Bool)])
    func fsAndFaReadAnythingButANumberAsZero(_ value: Value, _ warns: Bool) {
        #expect(Self.facets(["$fs": value]) == (warns ? [Self.size] : []))
        #expect(Self.facets(["$fa": value]) == (warns ? [Self.angle] : []))
    }

    @Test func theyComeInOrderBeforeTheParameters() {
        #expect(Self.facets(["$fa": .number(0), "$fs": .number(0), "$fn": .number(-1)])
            == [Self.negative, Self.size, Self.angle])
        let messages = ModuleValueWarnings.messages(module: ExperimentalBuiltins.importName,
                                                    value: { $0 == "origin" ? .number(1) : .undef },
                                                    special: { $0 == "$fn" ? .number(-1) : BuiltinNames.specialDefaults[$0] ?? .undef })
        #expect(messages == [Self.negative, "Unable to convert import(..., origin=1) parameter to vec2"])
    }

    @Test func aModuleThatDoesntReadThemSaysNothing() {
        #expect(ModuleValueWarnings.messages(module: "offset", value: { _ in .undef }) { _ in .number(-1) }.isEmpty)
    }
}
