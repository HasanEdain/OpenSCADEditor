import Foundation
import Testing
@testable import SCADEditor

/// `polygon`'s and `polyhedron`'s branches, each answer OpenSCAD
/// 2026.10.31's own (`ModuleValueOracleTests` checks them all against it
/// where it's installed).
struct ModulePointWarningsTests {

    private static func numbers(_ values: Double...) -> Value { .vector(values.map(Value.number)) }
    private static let triangle = Value.vector([numbers(0, 0), numbers(1, 0), numbers(0, 1)])

    @Test(arguments: [
        (-1e30, UInt64(0)), (-0.5, 0), (.nan, 0), (2.9, 2), (1e19, 10_000_000_000_000_000_000),
        (0x1p64, .max), (.infinity, .max),
    ] as [(Double, UInt64)])
    func anIndexConvertsAsSizeTDoes(_ number: Double, _ index: UInt64) {
        #expect(ModuleValueWarnings.pointIndex(number) == index)
    }

    @Test func pointsThatArentAVectorStopTheCheck() {
        #expect(ModuleValueWarnings.polyhedron(points: .string("s"), faces: .string("t"))
            == ["Unable to convert points = \"s\" to a vector of coordinates"])
    }

    @Test func eachPointIsCheckedAndCountsTowardTheBounds() {
        let points = Value.vector([Self.numbers(0, 0), .string("a"), Self.numbers(0, 1)])
        #expect(ModuleValueWarnings.polygon(points: points, paths: .vector([Self.numbers(0, 1, 3)])) == [
            "Unable to convert points[1] = \"a\" to a vec2 of numbers",
            "Point index 3 is out of bounds (from paths[0][2])",
        ])
    }

    @Test func pathsMayBeLeftOutButFacesMayNot() {
        #expect(ModuleValueWarnings.polygon(points: Self.triangle, paths: .undef).isEmpty)
        #expect(ModuleValueWarnings.polyhedron(points: .vector([]), faces: .undef)
            == ["Unable to convert faces = undef to a vector of vector of point indices"])
    }

    @Test func aPolyhedronsPointReadsAsTranslateReadsItsVector() {
        let points = Value.vector([Self.numbers(0, 0), .vector([.number(.nan), .string("a")]), Self.numbers(1, .infinity, 0)])
        #expect(ModuleValueWarnings.polyhedron(points: points, faces: .vector([]))
            == ["Unable to convert points[2] = [1, inf, 0] to a vec3 of numbers"])
    }

    @Test func eachEntryIsWarnedOfInOrder() {
        let paths = Value.vector([Self.numbers(0, 9), .string("a"), .vector([.number(0), .undef])])
        #expect(ModuleValueWarnings.polygon(points: Self.triangle, paths: paths) == [
            "Point index 9 is out of bounds (from paths[0][1])",
            "Unable to convert paths[1] = \"a\" to a vector of numbers",
            "Unable to convert paths[2][1] = undef to a number",
        ])
    }
}
