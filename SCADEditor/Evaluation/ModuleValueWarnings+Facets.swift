import Foundation

/// `$fn`, `$fs` and `$fa`, as the modules that make facets read them while
/// OpenSCAD 2026.10.31 evaluates the file, before their own parameters.
/// Anything but a number reads as 0, so an unset-looking `$fs = undef`
/// clamps, while `nan`, which compares false, says nothing.
nonisolated extension ModuleValueWarnings {

    /// The modules that read the facet variables as they evaluate. `offset`
    /// and the rest read them only while building geometry, if at all.
    static let facetReaders: Set<String> = [
        "circle", "sphere", "cylinder", "linear_extrude", "rotate_extrude", ExperimentalBuiltins.importName,
    ]
    /// The least `$fs` and `$fa` OpenSCAD keeps, clamping smaller ones to it.
    static let leastFacetSize = 0.01

    /// The warnings for the facet variables `special` gives, in the order
    /// OpenSCAD reads them.
    static func facets(_ special: Lookup) -> [String] {
        func number(_ name: String) -> Double { special(name).number ?? 0 }
        var warnings: [String] = []
        if number("$fn") < 0 { warnings.append("$fn negative - setting to 0") }
        for name in ["$fs", "$fa"] where number(name) < leastFacetSize {
            warnings.append("\(name) too small - clamping to \(String(format: "%f", leastFacetSize))")
        }
        return warnings
    }
}
