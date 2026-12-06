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

    /// The built-in modules that take children: OpenSCAD warns `does not
    /// support child modules` for each of the others, which
    /// `BuiltinChildrenTests` checks against it.
    static let modulesTakingChildren: Set<String> = [
        "translate", "rotate", "scale", "resize", "mirror", "multmatrix", "color", "offset", "minkowski", "hull",
        "union", "difference", "intersection", "render", "echo", "assert", "linear_extrude", "rotate_extrude",
        "projection", "group", "intersection_for", "fill",
    ]

    /// The built-in module whose arguments are loop variables, as `for`'s
    /// are; to the parser it is an ordinary call.
    static let loopModule = "intersection_for"

    /// The built-in module that runs the calling module's children.
    static let childrenModule = "children"
    /// The `$` variables a module call sets: how many children it was
    /// given, and how many module calls are running.
    static let childrenVariable = "$children"
    static let parentModulesVariable = "$parent_modules"
    /// The built-in function that names the running modules.
    static let parentModuleFunction = "parent_module"

    static let functions: Set<String> = [
        "abs", "sign", "sin", "cos", "tan", "acos", "asin", "atan", "atan2", "floor", "round", "ceil",
        "ln", "log", "pow", "sqrt", "exp", "min", "max", "norm", "cross", "len", "concat", "lookup",
        "str", "chr", "ord", "search", "version", "version_num", "parent_module", "is_undef",
        "is_bool", "is_num", "is_string", "is_list", "is_function", "is_object", "rands",
        "textmetrics", "fontmetrics", "dxf_dim", "dxf_cross",
    ]

    /// The `$` variable that depends on how OpenSCAD runs: true for a
    /// preview, a `.csg` export included, false for a render such as `.stl`.
    static let previewVariable = "$preview"

    /// `$` variables OpenSCAD always sets, with their values when nothing
    /// sets them, as OpenSCAD 2026.10.31 echoes them; `$preview` too.
    /// `$children` and `$parent_modules` are set only inside a module, so
    /// they aren't here: outside one they are unknown.
    static let specialDefaults: [String: Value] = [
        "$fn": .number(0), "$fa": .number(12), "$fs": .number(2), "$t": .number(0),
        "$vpr": .vector([.number(55), .number(0), .number(25)]),
        "$vpt": .vector([.number(0), .number(0), .number(0)]),
        "$vpd": .number(140), "$vpf": .number(22.5),
    ]

    static let specialVariables = Set(specialDefaults.keys).union([previewVariable])

    /// Built-in variables that aren't `$` variables, with their values. Only
    /// `PI`: OpenSCAD 2026.10.31 has no `INF`, `NAN`, `E` or `TAU`.
    static let constants: [String: Value] = ["PI": .number(Double.pi)]
}
