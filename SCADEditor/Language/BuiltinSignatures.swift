import Foundation

/// The leading arguments completion inserts for each built-in (`BuiltinNames`),
/// a table of our own (`ENGINEERING_LOCAL.md`): nothing is copied from the
/// OpenSCAD manual. A module's slots are a prefix of its real positional
/// parameters, each name and position checked by running OpenSCAD 2026.10.31
/// (`BuiltinSignatureTests`); a module that has one takes its vector form,
/// `cube([x, y, z])`. A built-in function's names are ours, since OpenSCAD
/// ignores argument names on them; only their number is checked.
nonisolated enum BuiltinSignatures {

    static let modules: [String: BuiltinSignature] = [
        "cube": .vector("size", "x", "y", "z"),
        "square": .vector("size", "x", "y"),
        "translate": .vector("v", "x", "y", "z"),
        "rotate": .vector("a", "x", "y", "z"),
        "scale": .vector("v", "x", "y", "z"),
        "mirror": .vector("v", "x", "y", "z"),
        "resize": .vector("newsize", "x", "y", "z"),
        "color": .vector("c", "r", "g", "b", "a"),
        "sphere": .parameters("r"),
        "circle": .parameters("r"),
        "cylinder": .parameters("h", "r1", "r2"),
        "polyhedron": .parameters("points", "faces"),
        "polygon": .parameters("points", "paths"),
        "text": .parameters("text", "size", "font"),
        "import": .parameters("file"),
        "surface": .parameters("file", "center"),
        "multmatrix": .parameters("m"),
        "offset": .parameters("r"),
        "linear_extrude": .parameters("height"),
        "rotate_extrude": .parameters("angle"),
        "projection": .parameters("cut"),
        "minkowski": BuiltinSignature(), "hull": BuiltinSignature(), "union": BuiltinSignature(),
        "difference": BuiltinSignature(), "intersection": BuiltinSignature(), "render": BuiltinSignature(),
        "children": BuiltinSignature(), "group": BuiltinSignature(), "fill": BuiltinSignature(),
        // Statements to the parser, of any arguments: completed by name.
        "echo": BuiltinSignature(), "assert": BuiltinSignature(), "intersection_for": BuiltinSignature(),
    ]

    static let functions: [String: BuiltinSignature] = [
        "abs": .parameters("x"), "sign": .parameters("x"),
        "sin": .parameters("degrees"), "cos": .parameters("degrees"), "tan": .parameters("degrees"),
        "acos": .parameters("x"), "asin": .parameters("x"), "atan": .parameters("x"), "atan2": .parameters("y", "x"),
        "floor": .parameters("x"), "round": .parameters("x"), "ceil": .parameters("x"),
        "ln": .parameters("x"), "log": .parameters("x"), "pow": .parameters("base", "exponent"),
        "sqrt": .parameters("x"), "exp": .parameters("x"), "min": .parameters("a", "b"), "max": .parameters("a", "b"),
        "norm": .parameters("v"), "cross": .parameters("a", "b"), "len": .parameters("v"),
        "concat": .parameters("a", "b"), "lookup": .parameters("key", "table"), "str": .parameters("value"),
        "chr": .parameters("code"), "ord": .parameters("character"), "search": .parameters("match", "list"),
        "version": BuiltinSignature(), "version_num": BuiltinSignature(), "parent_module": .parameters("n"),
        "is_undef": .parameters("x"), "is_bool": .parameters("x"), "is_num": .parameters("x"),
        "is_string": .parameters("x"), "is_list": .parameters("x"), "is_function": .parameters("x"),
        "is_object": .parameters("x"), "rands": .parameters("min", "max", "count"),
        "textmetrics": .parameters("text"), "fontmetrics": BuiltinSignature(),
        "dxf_dim": .parameters("file"), "dxf_cross": .parameters("file"),
    ]

    /// The gated modules' (`ExperimentalBuiltins.modules`), checked with
    /// their features enabled.
    static let gatedModules: [String: BuiltinSignature] = [
        ExperimentalBuiltins.roofName: .parameters("method", "convexity"),
    ]

    /// The gated functions' (`ExperimentalBuiltins.functions`): `object()`
    /// takes any number of members, so it is completed by name.
    static let gatedFunctions: [String: BuiltinSignature] = [
        ExperimentalBuiltins.importName: .parameters("file"),
        "object": BuiltinSignature(),
        "has_key": .parameters("object", "key"),
    ]

    /// The signature of the built-in `name` in `namespace`, stock or gated.
    static func signature(of name: String, in namespace: Namespace) -> BuiltinSignature? {
        switch namespace {
        case .module: modules[name] ?? gatedModules[name]
        case .function: functions[name] ?? gatedFunctions[name]
        case .variable: nil
        }
    }
}
