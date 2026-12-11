import Foundation

/// Every parameter of each built-in module, in position order: a table of
/// our own (`ENGINEERING_LOCAL.md`), each name and position checked by
/// running OpenSCAD 2026.10.31 (`BuiltinModuleParameterTests`). Every
/// parameter can be given by position. `echo` and `intersection_for` are
/// absent: OpenSCAD checks neither's arguments. `roof` is here though it
/// exists only under its feature; whether it exists is
/// `ExperimentalBuiltins`' question.
nonisolated enum BuiltinModuleParameters {

    static let children = ["index"]
    static let assert = ["condition", "message"]
    static let roof = ["method", "convexity"]

    static let modules: [String: [String]] = [
        "cube": ["size", "center"],
        "sphere": ["r", "d", "style"],
        "cylinder": ["h", "r1", "r2", "center", "r", "d", "d1", "d2"],
        "polyhedron": ["points", "faces", "convexity"],
        "square": ["size", "center"],
        "circle": ["r", "d"],
        "polygon": ["points", "paths", "convexity"],
        "text": ["text", "size", "font", "direction", "language", "script", "halign", "valign", "spacing", "em"],
        "import": ["file", "layer", "convexity", "origin", "scale", "width", "height", "filename", "layername",
                   "center", "dpi", "id"],
        "surface": ["file", "center", "convexity", "invert"],
        "translate": ["v"],
        "rotate": ["a", "v"],
        "scale": ["v"],
        "resize": ["newsize", "auto", "convexity"],
        "mirror": ["v"],
        "multmatrix": ["m"],
        "color": ["c", "alpha"],
        "offset": ["r", "delta", "chamfer"],
        "minkowski": ["convexity"],
        "render": ["convexity"],
        "linear_extrude": ["height", "v", "scale", "center", "twist", "slices", "segments", "convexity", "h"],
        "rotate_extrude": ["angle", "start", "convexity", "a"],
        "projection": ["cut", "convexity"],
        "hull": [], "union": [], "difference": [], "intersection": [], "group": [], "fill": [],
        BuiltinNames.childrenModule: children,
        "assert": assert,
        ExperimentalBuiltins.roofName: roof,
    ]
}
