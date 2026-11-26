import Foundation

/// Where an operation reports a warning: OpenSCAD's message, which the
/// evaluator places on the expression's line.
typealias Warn = (String) -> Void

/// The operators as the evaluator runs them: as `binary` and `unary`, and
/// warning as OpenSCAD 2026.10.31 does (checked by running it) when an
/// operator is given types it doesn't take. Element by element work on
/// vectors stays silent, as there.
nonisolated extension Value {

    static func binary(_ symbol: Symbol, _ left: Value, _ right: Value, warn: Warn) -> Value {
        if symbol == .star { return multiply(left, right, warn: warn) }
        guard symbol == .equal || symbol == .notEqual || accepts(symbol, left, right) else {
            if case .undef = left, case .undef = right, isComparison(symbol) {
                // OpenSCAD words this one case the other way round.
                warn("operation undefined (undefined \(symbol.rawValue) undefined)")
            } else {
                warn("undefined operation (\(left.typeName) \(symbol.rawValue) \(right.typeName))")
            }
            return .undef
        }
        return binary(symbol, left, right)
    }

    static func unary(_ symbol: Symbol, _ operand: Value, warn: Warn) -> Value {
        switch (symbol, operand) {
        case (.minus, .number), (.minus, .vector), (.bitNot, .number), (.bang, _), (.plus, _):
            return unary(symbol, operand)
        default:
            warn("undefined operation (\(symbol.rawValue)\(operand.typeName))")
            return .undef
        }
    }

    /// Whether `symbol` takes this pair of types (`*` decides for itself).
    private static func accepts(_ symbol: Symbol, _ left: Value, _ right: Value) -> Bool {
        switch (symbol, left, right) {
        case (_, .number, .number): true
        case (.plus, .vector, .vector), (.minus, .vector, .vector): true
        case (.slash, .vector, .number), (.slash, .number, .vector): true
        case (_, .string, .string), (_, .bool, .bool), (_, .vector, .vector): isComparison(symbol)
        default: false
        }
    }

    private static func isComparison(_ symbol: Symbol) -> Bool {
        [.less, .lessOrEqual, .greater, .greaterOrEqual].contains(symbol)
    }
}
