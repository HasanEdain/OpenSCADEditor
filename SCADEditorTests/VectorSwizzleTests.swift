import Foundation
import Testing
@testable import SCADEditor

/// A vector's members with and without `vector-swizzle`, each answer
/// OpenSCAD 2026.10.31's own. `VectorSwizzle.scad` and
/// `VectorSwizzleOff.scad` check the common cases through the evaluator.
struct VectorSwizzleTests {

    private static let v = Value.vector([.number(1), .number(2), .number(3), .number(4)])

    private static func numbers(_ values: Double...) -> Value { .vector(values.map(Value.number)) }

    @Test(arguments: [
        ("x", Value.number(1)), ("w", .number(4)), ("a", .number(4)), ("xy", numbers(1, 2)), ("ra", numbers(1, 4)),
        ("wwww", numbers(4, 4, 4, 4)), ("xyzwx", .undef), ("xr", .undef), ("X", .undef), ("xY", .undef),
        ("q", .undef), ("", .undef),
    ])
    func underTheFeatureLettersFromOneSetPick(_ name: String, _ expected: Value) {
        #expect(Evaluator.member(Self.v, name, swizzle: true) == expected)
    }

    @Test(arguments: [("x", Value.number(1)), ("z", .number(3)), ("w", .undef), ("r", .undef), ("xy", .undef)])
    func withoutItOnlyXYZNameElements(_ name: String, _ expected: Value) {
        #expect(Evaluator.member(Self.v, name, swizzle: false) == expected)
    }

    @Test func aLetterPastTheEndIsAnUndefElement() {
        #expect(Evaluator.member(.vector([.number(1)]), "yx", swizzle: true) == .vector([.undef, .number(1)]))
        #expect(Evaluator.member(.vector([]), "x", swizzle: true) == .undef)
    }

    @Test(arguments: [Value.string("abc"), .number(5), .bool(true), .undef])
    func anythingButAVectorIsUndef(_ value: Value) {
        #expect(Evaluator.member(value, "xy", swizzle: true) == .undef)
    }

    @Test func anObjectIsReadByKeyEitherWay() {
        let object = ObjectValue([("xy", .number(8))])
        #expect(Evaluator.member(.object(object), "xy", swizzle: true) == .number(8))
        #expect(Evaluator.member(.object(object), "yx", swizzle: true) == .undef)
    }
}
