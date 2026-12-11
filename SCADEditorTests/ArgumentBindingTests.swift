import Foundation
import Testing
@testable import SCADEditor

/// How a call's arguments match parameters, each case's answer what
/// OpenSCAD 2026.10.31 echoed and warned for it when run.
struct ArgumentBindingTests {

    /// Arguments written as `name=value` or `value`, each value a number.
    private static func binding(_ written: [String], parameters: [String] = ["a", "b", "c"]) -> ArgumentBinding {
        let arguments = written.map { text in
            let parts = text.split(separator: "=").map(String.init)
            return parts.count == 2
                ? ObjectFunctions.Argument(name: parts[0], value: .number(Double(parts[1]) ?? .nan))
                : ObjectFunctions.Argument(name: nil, value: .number(Double(text) ?? .nan))
        }
        return ArgumentBinding(arguments, parameters: parameters)
    }

    private static func values(_ binding: ArgumentBinding) -> [Double?] {
        binding.sources.indices.map { binding.value(at: $0)?.number }
    }

    private static let valueCases: [([String], [Double?])] = [
        ([], [nil, nil, nil]),
        (["1", "2", "3"], [1, 2, 3]),
        (["a=1", "2"], [1, 2, nil]),                    // an unnamed one skips a named parameter
        (["2", "3", "b=1"], [2, 1, nil]),               // a later name overrides
        (["2", "b=1", "3"], [2, 1, 3]),
        (["1", "a=2", "3"], [2, 3, nil]),
        (["c=9", "1", "2", "3"], [1, 2, 9]),
        (["1", "b=2", "a=3"], [3, 2, nil]),
        (["a=1", "a=2"], [2, nil, nil]),                // the last of a repeated name wins
    ]

    @Test(arguments: valueCases)
    func eachParameterTakesOpenSCADsValue(_ written: [String], _ expected: [Double?]) {
        #expect(Self.values(Self.binding(written)) == expected)
    }

    private static let warningCases: [([String], [String])] = [
        ([], []),
        (["1", "2", "3", "4", "5"], ["Too many unnamed arguments supplied"]),   // once a call
        (["a=1", "b=2", "c=3", "4"], ["Too many unnamed arguments supplied"]),
        (["zzz=1", "1", "2", "3", "4"], ["variable \"zzz\" not specified as parameter",
                                         "Too many unnamed arguments supplied"]),
        (["1", "2", "3", "4", "zzz=1", "5"], ["Too many unnamed arguments supplied",
                                              "variable \"zzz\" not specified as parameter"]),
        (["1", "a=2", "a=3"], ["argument \"a\" overrides positional argument",
                               "argument \"a\" supplied more than once"]),
        (["a=1", "zzz=2", "a=3", "zzz=4"], ["variable \"zzz\" not specified as parameter",
                                            "argument \"a\" supplied more than once",
                                            "argument \"zzz\" supplied more than once"]),
        (["$fn=1", "$fn=2"], ["argument \"$fn\" supplied more than once"]),
        (["$fn=1", "1"], []),                            // a `$` name is free
        (["a=1", "2", "3"], []),
    ]

    @Test(arguments: warningCases)
    func warningsComeInTheOrderTheArgumentsWereWritten(_ written: [String], _ expected: [String]) {
        #expect(Self.binding(written).warnings == expected)
    }

    @Test func aDollarArgumentThatSetsNoParameterIsPassedOn() {
        let binding = Self.binding(["$fn=1", "$fa=2", "$fn=3"])
        #expect(binding.specials.map(\.name) == ["$fn", "$fa", "$fn"])
        #expect(Self.values(binding) == [nil, nil, nil])
    }

    @Test func aDollarParameterTakesItsArgument() {
        let binding = Self.binding(["5", "$fn=6"], parameters: ["$fn", "b"])
        #expect(Self.values(binding) == [6, nil])
        #expect(binding.specials.isEmpty)
        #expect(binding.warnings == ["argument \"$fn\" overrides positional argument"])
    }

    @Test func withNoParametersEveryUnnamedArgumentIsTooMany() {
        let binding = Self.binding(["1", "2"], parameters: [])
        #expect(binding.sources.isEmpty)
        #expect(binding.value(at: 0) == nil)
        #expect(binding.warnings == ["Too many unnamed arguments supplied"])
    }
}
