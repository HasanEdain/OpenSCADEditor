import Foundation

/// The numeric built-ins. Angles are in degrees; the trigonometric
/// functions give exact values at the angles OpenSCAD makes exact (`sin(30)`
/// is 0.5, `cos(90)` is 0).
nonisolated extension BuiltinFunctions {

    static let math: [String: (BuiltinCall) -> Value] = [
        "abs": unary { abs($0) },
        "sign": unary { $0 > 0 ? 1 : $0 < 0 ? -1 : 0 },
        "floor": unary { $0.rounded(.down) },
        "ceil": unary { $0.rounded(.up) },
        "round": unary { $0.rounded(.toNearestOrAwayFromZero) },
        "sqrt": unary { sqrt($0) },
        "exp": unary { exp($0) },
        "ln": unary { Foundation.log($0) },
        "log": { call in
            guard call.expect(1 ... 2, saying: "2") else { return .undef }
            return call.arguments.count == 2 ? binary(countChecked: true) { Foundation.log($1) / Foundation.log($0) }(call)
                                             : unary(countChecked: true) { log10($0) }(call)
        },
        "pow": binary { pow($0, $1) },
        "sin": unary(sinDegrees),
        "cos": unary(cosDegrees),
        "tan": unary(tanDegrees),
        "asin": unary(asinDegrees),
        "acos": unary(acosDegrees),
        "atan": unary { degrees(atan($0)) },
        "atan2": binary { degrees(atan2($0, $1)) },
    ]

    /// One number. `countChecked` when the caller has checked the count
    /// itself, as `log`, which takes one or two, does.
    private static func unary(countChecked: Bool = false,
                              _ operation: @escaping (Double) -> Double) -> (BuiltinCall) -> Value {
        { call in
            guard countChecked || call.expect(1), let x = call.number(0) else { return .undef }
            return .number(operation(x))
        }
    }

    private static func binary(countChecked: Bool = false,
                               _ operation: @escaping (Double, Double) -> Double) -> (BuiltinCall) -> Value {
        { call in
            guard countChecked || call.expect(2), let a = call.number(0), let b = call.number(1) else { return .undef }
            return .number(operation(a, b))
        }
    }

    private static let degreesPerHalfTurn = 180.0
    private static let fullTurn = 360.0
    private static let quarterTurn = 90.0
    private static let eighthTurn = 45.0
    private static let sixthTurn = 60.0
    private static let twelfthTurn = 30.0
    private static let squareRootOfThreeOverTwo = 3.0.squareRoot() / 2

    /// OpenSCAD's conversions, each a multiply by one constant; the order of
    /// operations shows in the last bit.
    private static let radiansPerDegree = Double.pi / degreesPerHalfTurn
    private static let degreesPerRadian = degreesPerHalfTurn / Double.pi

    private static func degrees(_ radians: Double) -> Double { radians * degreesPerRadian }
    private static func radians(_ degrees: Double) -> Double { degrees * radiansPerDegree }

    /// The angle in [0, 180) and whether it was in the second half-turn.
    private static func halfTurn(_ x: Double) -> (angle: Double, opposite: Bool) {
        var angle = fmod(x, fullTurn)
        if angle < 0 { angle += fullTurn }
        return angle >= degreesPerHalfTurn ? (angle - degreesPerHalfTurn, true) : (angle, false)
    }

    static func sinDegrees(_ x: Double) -> Double {
        guard x.isFinite else { return .nan }
        var (angle, opposite) = halfTurn(x)
        if angle > quarterTurn { angle = degreesPerHalfTurn - angle }
        let value: Double
        if angle < eighthTurn {
            value = angle == twelfthTurn ? 0.5 : sin(radians(angle))
        } else if angle == eighthTurn {
            value = 0.5.squareRoot()
        } else if angle == sixthTurn {
            value = squareRootOfThreeOverTwo
        } else {
            value = cos(radians(quarterTurn - angle))
        }
        return opposite ? -value : value
    }

    static func cosDegrees(_ x: Double) -> Double {
        guard x.isFinite else { return .nan }
        var (angle, opposite) = halfTurn(x)
        if angle > quarterTurn {
            angle = degreesPerHalfTurn - angle
            opposite.toggle()
        }
        let value: Double
        if angle > eighthTurn {
            value = angle == sixthTurn ? 0.5 : sin(radians(quarterTurn - angle))
        } else if angle == eighthTurn {
            value = 0.5.squareRoot()
        } else if angle == twelfthTurn {
            value = squareRootOfThreeOverTwo
        } else {
            value = cos(radians(angle))
        }
        return opposite ? -value : value
    }

    /// Exact at 0, 30, 45, 60 and 90 and their reflections; a pole is
    /// `inf` at 90 and `-inf` at 270, a full turn apart.
    static func tanDegrees(_ x: Double) -> Double {
        guard x.isFinite else { return .nan }
        var angle = fmod(x, fullTurn)
        if angle < 0 { angle += fullTurn }
        if angle == quarterTurn { return .infinity }
        if angle == fullTurn - quarterTurn { return -.infinity }
        angle = fmod(angle, degreesPerHalfTurn)
        let opposite = angle > quarterTurn
        if opposite { angle = degreesPerHalfTurn - angle }
        let value: Double
        switch angle {
        case 0: value = 0
        case twelfthTurn: value = (1.0 / 3).squareRoot()
        case eighthTurn: value = 1
        case sixthTurn: value = 3.0.squareRoot()
        default: value = tan(radians(angle))
        }
        return opposite ? -value : value
    }

    /// `asin` and `acos` are exact where `sin` and `cos` are: at the values
    /// they give for 30, 45 and 60 degrees.
    private static let exactArcSines: [Double: Double] = [
        0.5: twelfthTurn, -0.5: -twelfthTurn,
        0.5.squareRoot(): eighthTurn, -(0.5.squareRoot()): -eighthTurn,
        squareRootOfThreeOverTwo: sixthTurn, -squareRootOfThreeOverTwo: -sixthTurn,
    ]

    static func asinDegrees(_ x: Double) -> Double {
        exactArcSines[x] ?? degrees(asin(x))
    }

    static func acosDegrees(_ x: Double) -> Double {
        exactArcSines[x].map { quarterTurn - $0 } ?? degrees(acos(x))
    }
}
