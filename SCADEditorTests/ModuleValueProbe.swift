import Foundation
@testable import SCADEditor

/// One line of `Spikes/BuiltinModuleValues.md`'s probe: a call to a
/// built-in module, and the kinds of warning it can give.
struct ModuleValueProbe {

    let line: String
    /// Empty for a line OpenSCAD gives no value warning for: compared always.
    let kinds: Set<ModuleValueKind>

    /// The values each parameter is given, one a line.
    static let values = [
        "undef", "true", "\"s\"", "[]", "[1]", "[1, 2]", "[1, 2, 3]", "[1, 2, 3, 4]", "-1", "0", "2", "0/0", "1/0",
        "[1, \"a\", 3]", "[0 : 2]", "[[1, 2], [3, 4]]",
    ]
    /// Left out: `assert` stops OpenSCAD when it fails, and `children()`
    /// outside a module is the children leaf's concern.
    private static let skipped: Set<String> = ["assert", BuiltinNames.childrenModule]

    /// Every parameter of every module, alone, given each value by name; a
    /// module taking children gets `square(1)`.
    static func generated() -> [ModuleValueProbe] {
        let modules = BuiltinModuleParameters.modules.filter { !skipped.contains($0.key) }
        var probes: [ModuleValueProbe] = []
        for (module, parameters) in modules.sorted(by: { $0.key < $1.key }) {
            let child = takesChildren(module) ? " square(1);" : ";"
            for parameter in parameters {
                let kinds = ModuleValueKind.of(module: module, parameter: parameter).map { Set([$0]) } ?? []
                for value in values {
                    probes.append(ModuleValueProbe(line: "\(module)(\(parameter) = \(value))\(child)", kinds: kinds))
                }
            }
        }
        return probes
    }

    static func takesChildren(_ module: String) -> Bool {
        BuiltinNames.modulesTakingChildren.contains(module) || module == ExperimentalBuiltins.roofName
    }

    /// The generated lines, then those written by hand.
    static func all() -> [ModuleValueProbe] {
        generated() + byHand
    }
}
