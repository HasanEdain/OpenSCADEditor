import Foundation

/// The names OpenSCAD 2026.10.31 has built in, by namespace, as
/// `Tools/builtin-names.sh` found them by asking it. Rerun that script after
/// the pinned version changes and update these lists from its output.
nonisolated enum BuiltinNames {

    static let modules: Set<String> = [
        "cube", "sphere", "cylinder", "polyhedron", "square", "circle", "polygon", "text", "import",
        "surface", "translate", "rotate", "scale", "resize", "mirror", "multmatrix", "color", "offset",
        "minkowski", "hull", "union", "difference", "intersection", "render", "children", "echo",
        "assert", "linear_extrude", "rotate_extrude", "projection", "group", "intersection_for", "fill",
    ]

    /// The built-in module whose arguments are loop variables, as `for`'s
    /// are; to the parser it is an ordinary call.
    static let loopModule = "intersection_for"

    static let functions: Set<String> = [
        "abs", "sign", "sin", "cos", "tan", "acos", "asin", "atan", "atan2", "floor", "round", "ceil",
        "ln", "log", "pow", "sqrt", "exp", "min", "max", "norm", "cross", "len", "concat", "lookup",
        "str", "chr", "ord", "search", "version", "version_num", "parent_module", "is_undef",
        "is_bool", "is_num", "is_string", "is_list", "is_function", "is_object", "rands",
        "textmetrics", "fontmetrics", "dxf_dim", "dxf_cross",
    ]

    /// `$` variables OpenSCAD always sets. `$children` is set only inside a
    /// module, so it is not here; a module's `$` uses never go unresolved.
    static let specialVariables: Set<String> = [
        "$fn", "$fa", "$fs", "$t", "$preview", "$vpr", "$vpt", "$vpd", "$vpf", "$parent_modules",
    ]
}
