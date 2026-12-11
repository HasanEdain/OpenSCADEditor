import Foundation

/// A built-in module's own warnings about its argument values, in OpenSCAD
/// 2026.10.31's words and order (`Spikes/BuiltinModuleValues.md`; checked
/// against it by `ModuleValueOracleTests`). Only those it gives while it
/// evaluates the file: what a value does to the geometry is the render's.
nonisolated enum ModuleValueWarnings {

    /// A value by name, `undef` when nothing sets it.
    typealias Lookup = (String) -> Value

    /// `module`'s warnings, its parameters' values read through `value` and
    /// the `$` variables it sees through `special`: the facet variables
    /// first, for a module that reads them, then its parameters.
    static func messages(module: String, value: Lookup, special: Lookup) -> [String] {
        (facetReaders.contains(module) ? facets(special) : []) + parameters(module: module, value: value)
    }

    private static func parameters(module: String, value: Lookup) -> [String] {
        switch module {
        case "cube": size(of: "cube", value("size"), count: 3)
        case "square": size(of: "square", value("size"), count: 2)
        case "translate": VectorConversion.finiteVec3(value("v")) ? [] : [vecMessage("translate", value("v"))]
        case "mirror": VectorConversion.vec3(value("v")) == nil ? [vecMessage("mirror", value("v"))] : []
        case "scale": scale(value("v"))
        case "rotate": rotate(a: value("a"), v: value("v"))
        case ExperimentalBuiltins.importName: origin(value("origin"))
        case "polygon": polygon(points: value("points"), paths: value("paths"))
        case "polyhedron": polyhedron(points: value("points"), faces: value("faces"))
        case "circle": radius(value)
        case "sphere": radius(value) + sphereStyle(value("style"))
        case "text": text(value)
        case "linear_extrude": linearExtrude(value)
        case "rotate_extrude": rotateExtrude(value)
        case "color": colour(c: value("c"), alpha: value("alpha"))
        case "cylinder": cylinder(value)
        case "offset": offset(value)
        default: []
        }
    }
}
