import Foundation
@testable import SCADEditor

/// The lines one parameter alone can't show: pairs of parameters, ranges of
/// values, and the `$` facet variables.
extension ModuleValueProbe {

    private static func probes(_ kinds: Set<ModuleValueKind>, _ lines: [String]) -> [ModuleValueProbe] {
        lines.map { ModuleValueProbe(line: $0, kinds: kinds) }
    }

    static let byHand: [ModuleValueProbe] =
        probes([.vectors], vectors) + probes([.points], points) + probes([.facets], facets)
        + probes([.radius], radius) + probes([.facets, .radius], facetsBeforeRadius) + probes([.typed], typed)
        + probes([.colour], colour)

    private static let vectors = [
        "rotate(a = [1, 2, 3], v = [0, 0, 1]) square(1);",
        "rotate(a = [1, 2, 3], v = \"s\") square(1);",
        "rotate(a = [1, 2], v = [0, 0, 1]) square(1);",
        "rotate(a = 1, v = [0, 0, 1]) square(1);",
        "rotate(a = 1, v = \"s\") square(1);",
        "rotate(a = \"s\", v = \"s\") square(1);",
        "cube(size = 1, center = \"s\");",
        "square(size = [1, 2], center = 2);",
        "translate([1, 2]) square(1);",
        "mirror([0, 0, 0]) square(1);",
        "scale([0, 0, 0]) square(1);",
        // A vector `a` of up to three finite numbers ignores `v`; a number `a` reads `v` as a vec3.
        "rotate([1, 2], 5) square(1);", "rotate([], [0, 0, 1]) square(1);", "rotate([1, 2, 3], undef) square(1);",
        "rotate([1, 2, 3, 4], [0, 0, 1]) square(1);", "rotate([1, 1/0]) square(1);", "rotate([true]) square(1);",
        "rotate(a = [0 : 2], v = [0, 0, 1]) square(1);", "rotate(a = 1/0, v = [1, 2, 3, 4]) square(1);",
        "rotate(1, [1, 2]) square(1);", "rotate(1, [1, \"a\"]) square(1);", "rotate(1, [1, 1/0]) square(1);",
        "rotate(1, [1, 0/0, 0]) square(1);", "rotate(1, [1, \"a\", 3]) square(1);", "rotate(1, true) square(1);",
        "rotate(\"s\", [1, 2]) square(1);", "rotate() square(1);",
        // Size: exactly the count of numbers, `nan` and `inf` among them; a `bool` isn't one.
        "cube([1, 2, 0/0]);", "cube([1, 2, \"a\"]);", "cube([true, 1, 1]);", "cube(true);", "cube();",
        "square([1, \"a\"]);", "square([0/0, 1]);", "square(-1/0);",
        // Two elements always convert, as zeros when either isn't a number; translate then wants them finite.
        "translate([1, \"a\"]) square(1);", "translate([0/0, \"a\"]) square(1);", "translate([1/0, 1]) square(1);",
        "translate([1, 0/0, 3]) square(1);", "translate([1, 2, \"a\"]) square(1);", "translate() square(1);",
        "mirror([1, 0/0]) square(1);", "mirror([1, 1/0, 3]) square(1);", "mirror([1, \"a\"]) square(1);",
        "scale([1, 0/0, 3]) square(1);", "scale([true, 1, 1]) square(1);", "scale([1, \"a\"]) square(1);",
        "scale(0/0) square(1);",
        // `origin`: exactly two finite numbers.
        "import(\"x.svg\", origin = [1, 0/0]);", "import(\"x.svg\", origin = [1, \"a\"]);",
        "import(\"x.svg\", origin = [true, 1]);", "import(\"x.svg\", origin = 1);",
    ]

    private static let points = [
        "polygon(points = [[0, 0], [1, 0], [0, 1]], paths = [[0, 1, 5]]);",
        "polygon(points = [[0, 0], [1, 0], [0, 1]], paths = [[0, 1, -1]]);",
        "polygon(points = [[0, 0], [1, 0], [0, 1]], paths = [[0, \"a\", 2]]);",
        "polygon(points = [[0, 0], [1, 0], [0, 1]], paths = [0, 1, 2]);",
        "polygon(points = [[0, 0], [1, 0], [0, 1]], paths = [[0, 1, 2], [0, 9]]);",
        "polygon(points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]]);",
        "polygon(points = [[0, 0], [1, 0/0], [0, 1]]);",
        "polyhedron(points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = [[0, 1, 9]]);",
        "polyhedron(points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = [[0, 1, \"a\"]]);",
        "polyhedron(points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = [0, 1, 2]);",
        "polyhedron(points = [[0, 0], [1, 0], [0, 1]], faces = [[0, 1, 2]]);",
        "polyhedron(points = [[0, 0, 0], [1, 0, 0], [0, 1, 0]]);",
        // An index converts as `size_t` does: truncated, negative and `nan` 0, saturating.
        "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1.5, 2.9]]);", "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, -1e30]]);",
        "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, 0/0]]);", "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, 1/0]]);",
        "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, 1e19]]);", "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, 1e30]]);",
        // Bounds count every point given, converted or not.
        "polygon([[0, 0], \"a\", [0, 1]], [[0, 1, 2]]);", "polygon([[0, 0], \"a\", [0, 1]], [[0, 1, 3]]);",
        "polygon([], [[0]]);", "polyhedron([], [[0, 1, 2]]);", "polyhedron([[0, 0, 0], \"a\", [0, 1, 0]], [[0, 1, 2, 3]]);",
        // Each path or face, each entry, in order; points that aren't a vector stop the check.
        "polygon([[0, 0], [1, 0], [0, 1]], [[0, 9], \"a\", [7]]);", "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, undef]]);",
        "polygon([[0, 0], [1, 0], [0, 1]], [[0, 1, true]]);", "polygon([[0, 0], [1, 0], [0, 1]], [[0 : 2]]);",
        "polygon([[0, 0], [1, 0], [0, 1]], \"abc\");", "polygon([[0, 0], [1, 0], [0, 1]], [[]]);",
        "polygon(\"s\", [[0, 1, 9]]);", "polyhedron(\"s\", \"t\");", "polyhedron([[0, 0, 0]], [[0, [1]], [0 : 1]]);",
        "polyhedron([[0, 0, 0], [1, 0, 0], [0, 1, 0]], faces = undef);", "polyhedron([], []);",
        // Points: a polygon's exactly two finite numbers; a polyhedron's as `translate` reads them.
        "polygon([[0, 0], \"a\", [1, 2, 3], [true, 1], [1]]);", "polygon([[0, 0], [1, 1/0], [0, 1]]);",
        "polyhedron([[0, 0], [0/0, \"a\"], [0, 1]], [[0, 1, 2]]);",
        "polyhedron([[0, 0, 0], [1, 1/0, 0], [0, 1, 0]], [[0, 1, 2]]);",
        "polyhedron([[0, 0, 0], \"a\", [1, 2], [true, 1, 1]], [[0, 1, 2]]);",
    ]

    /// Each facet variable's edges on `circle`; the common ones on every
    /// module that makes facets, and on one that doesn't.
    private static let facets = [
        "circle(1, $fn = -1);", "circle(1, $fn = 0);", "circle(1, $fn = 0/0);", "circle(1, $fn = \"s\");",
        "circle(1, $fs = 0);", "circle(1, $fs = -1);", "circle(1, $fs = 0.001);", "circle(1, $fs = 0.01);",
        "circle(1, $fs = 1/0);", "circle(1, $fa = 0);", "circle(1, $fa = 0.001);", "circle(1, $fa = 0.01);",
        "circle(1, $fn = -1, $fs = 0, $fa = 0);",
        "sphere(1, $fn = -1);", "sphere(1, $fs = 0);", "sphere(1, $fa = 0);",
        "cylinder(h = 1, r = 1, $fn = -1);", "cylinder(h = 1, r = 1, $fs = 0);", "cylinder(h = 1, r = 1, $fa = 0);",
        "rotate_extrude($fn = -1) square(1);", "rotate_extrude($fs = 0) square(1);",
        "rotate_extrude($fa = 0) square(1);",
        "linear_extrude(height = 1, $fn = -1) square(1);", "linear_extrude(height = 1, $fs = 0) square(1);",
        "linear_extrude(height = 1, $fa = 0) square(1);",
        "linear_extrude(height = 1, $fn = -1) circle(1);",
        "linear_extrude(height = 1) circle(1, $fn = -1);",
        "cube(1, $fn = -1);",
        // `$fn` warns only when a negative number; `$fs` and `$fa` read anything but a number as 0.
        "circle(1, $fn = -1/0);", "circle(1, $fn = -0.5);", "circle(1, $fn = 1/0);", "circle(1, $fn = undef);",
        "circle(1, $fn = true);", "circle(1, $fs = 0.00999);", "circle(1, $fs = 0/0);", "circle(1, $fs = \"s\");",
        "circle(1, $fs = undef);", "circle(1, $fs = -1/0);", "circle(1, $fa = 0/0);", "circle(1, $fa = \"s\");",
        "circle(1, $fa = undef);", "circle(1, $fa = -5);", "circle(1, $fa = 1/0);",
        // `import` reads them too, `offset` and the transforms don't; a child inherits them.
        "import(\"x.svg\", $fn = -1);", "import(\"x.svg\", origin = 1, $fs = 0);", "offset(r = 1, $fn = -1) square(1);",
        "translate([1, 0], $fn = -1) circle(1);", "rotate_extrude($fn = -1) circle(1);",
        "polygon([[0, 0], [1, 0], [0, 1]], $fn = -1);", "text(\"a\", $fn = -1);",
        "module facet_probe() circle(1); facet_probe($fs = 0);", "let($fn = -1) sphere(1);",
    ]

    private static let radius = [
        "circle(r = 1, d = 2);", "circle(r = undef, d = 2);", "circle(r = \"s\", d = 2);",
        "sphere(r = 1, d = 2);",
        "cylinder(h = 1, r = 1, d = 2);", "cylinder(h = 1, r1 = 1, d1 = 2);", "cylinder(h = 1, r2 = 1, d2 = 2);",
        "cylinder(h = 1, r = 1, r1 = 2);", "cylinder(h = 1, r = 1, r2 = 2);", "cylinder(h = 1, d = 1, d1 = 2);",
        "cylinder(h = 1, d = 1, d2 = 2);", "cylinder(h = 1, r = 1, d1 = 2);", "cylinder(h = 1, d = 1, r1 = 2);",
        "cylinder(h = 1, r = 1, d = 2, r1 = 1, d1 = 2);",
        "offset(r = 1, delta = 1) square(1);", "offset(delta = 1, r = 1) square(1);",
        "offset(r = undef, delta = 1) square(1);", "offset(r = 1, chamfer = true) square(1);",
        // Given means a number, `nan` and `inf` among them.
        "circle(r = 1, d = 0/0);", "circle(r = 1/0, d = 2);", "circle(r = 1, d = true);", "circle(r = 1, d = [1]);",
        "circle(1, d = 2);", "sphere(r = 1, d = \"s\");",
        "cylinder(h = 1, r = 1, d = 2, r1 = 1, d1 = 2, r2 = 1, d2 = 2);", "cylinder(h = 1, r = 0/0, r1 = 2);",
        "cylinder(h = 1, r = \"s\", r1 = 2);", "cylinder(h = 1, r = 1, r2 = [2]);", "cylinder(1, 1, 2, d = 3);",
        "cylinder(1, 1, d2 = 3);", "cylinder(h = 1, d = 1, d1 = 2, d2 = 3, r = 4);",
        "offset(r = 0/0, delta = 1) square(1);", "offset(1, 2) square(1);", "offset(r = 1, delta = \"s\") square(1);",
        "offset(r = 1, delta = 1, chamfer = true) square(1);",
    ]

    /// OpenSCAD gives the facet warnings first.
    private static let facetsBeforeRadius = [
        "circle(r = 1, d = 2, $fs = 0);",
        "cylinder(h = 1, r = 1, d = 2, $fn = -1);",
    ]

    private static let typed = [
        "text(1, size = \"x\");", "text(\"a\", size = \"x\", font = 1);", "text(\"a\", halign = \"middle\");",
        "sphere(1, style = \"orig\");", "sphere(1, style = \"octa\");", "sphere(1, style = \"ORIG\");",
        "linear_extrude(height = 1, h = 2) square(1);", "linear_extrude(1, h = 2) square(1);",
        "linear_extrude(height = 1, v = [0, 0, 1]) square(1);", "linear_extrude(height = 1, v = [0, 0]) square(1);",
        "linear_extrude(height = 1, scale = [1, 2]) square(1);", "linear_extrude(height = 1, scale = -1) square(1);",
        "linear_extrude(height = 1, slices = -1) square(1);", "linear_extrude(height = 1, segments = 2.5) square(1);",
        "rotate_extrude(angle = 90, a = 90) square(1);", "rotate_extrude(a = 90, angle = 90) square(1);",
        // Each module's own reading order, not the order written.
        "text(em = \"x\", spacing = \"x\", valign = 1, halign = 1, script = 1, language = 1, direction = 1, font = 1, size = \"x\", text = 1);",
        "linear_extrude(segments = \"x\", slices = \"x\", scale = \"x\", v = 1, height = \"x\") square(1);",
        "linear_extrude(height = 1, h = 2, v = 1) square(1);", "text(text = function(x) x);",
        // `height` wins over `h` unless `undef`; a pair warns only when both aren't `undef`.
        "linear_extrude(height = \"x\", h = 2) square(1);", "linear_extrude(height = 1, h = \"x\") square(1);",
        "linear_extrude(height = undef, h = 2) square(1);", "linear_extrude(v = 1, h = \"x\") square(1);",
        "rotate_extrude(angle = undef, a = 90) square(1);", "rotate_extrude(angle = 0/0, a = 0/0) square(1);",
        "rotate_extrude(90, a = 90) square(1);",
        // `v` is three numbers, `nan` and `inf` among them; `scale` finite; the counts finite.
        "linear_extrude(v = [1, 0/0, 1]) square(1);", "linear_extrude(v = [true, 1, 1]) square(1);",
        "linear_extrude(scale = [1, 1/0]) square(1);", "linear_extrude(scale = [true, 1]) square(1);",
        "linear_extrude(scale = -1/0) square(1);", "linear_extrude(slices = -1/0) square(1);",
        "linear_extrude(height = -1/0) square(1);", "linear_extrude(height = 1e30) square(1);",
        // `style` is case-sensitive and written unescaped; it comes after the radius.
        "sphere(1, style = \"\");", "sphere(1, style = \"a\\\"b\");", "sphere(1, style = function(x) x);",
    ]

    private static let colour = [
        "color([2, 0, 0]) square(1);", "color([0, 2, 3]) square(1);", "color([-1, 0, 0]) square(1);",
        "color([0, 0, 0, 2]) square(1);", "color([2, 2, 2, 2]) square(1);", "color([0/0, 0, 0]) square(1);",
        "color(\"red\", alpha = 2) square(1);", "color(\"red\", alpha = -1) square(1);",
        "color(\"red\", alpha = 1/0) square(1);", "color(\"red\", 0.5) square(1);",
        "color([1, 0, 0, 0.5], alpha = 2) square(1);",
        "color(\"RED\") square(1);", "color(\"RebeccaPurple\") square(1);", "color(\"transparent\") square(1);",
        "color(\"nosuch\") square(1);", "color(\"\") square(1);",
        "color(\"#f00\") square(1);", "color(\"#f00f\") square(1);", "color(\"#ff0000\") square(1);",
        "color(\"#ff000080\") square(1);", "color(\"#FF0000\") square(1);", "color(\"#ff00\") square(1);",
        "color(\"#ff00000\") square(1);", "color(\"#gg0000\") square(1);", "color(\"ff0000\") square(1);",
        // A name exactly, in any case; a code of 3, 4, 6 or 8 ASCII hex digits; the text written raw.
        "color(\" red\") square(1);", "color(\"lightgoldenrod\") square(1);", "color(\"none\") square(1);",
        "color(\"#\") square(1);", "color(\"#fffff\") square(1);", "color(\"#f00 \") square(1);",
        "color(\"#ＦＦＦ\") square(1);", "color(\"a\\\"b\") square(1);", "color(\"é\") square(1);",
        "color(\"nosuch\", alpha = 2) square(1);",
        // A vector's first four numbers, others skipped; checked and written as a 32-bit float.
        "color([1, 2, 3, 4, 5]) square(1);", "color([0.5, true, 2]) square(1);", "color([1, \"a\", 3]) square(1);",
        "color([1/0, 0, 0]) square(1);", "color([-1/0, 0, 0]) square(1);", "color([1 + 1e-9, 0, 0]) square(1);",
        "color([-1e-9, 0, 0]) square(1);", "color([-1e-46, 0, 0]) square(1);", "color([1.25, 0, 0]) square(1);",
        "color([1.35, 0, 0]) square(1);", "color([123456789, 0, 0]) square(1);", "color([1e20, 0, 0]) square(1);",
        "color([1, 0, 0, 2], alpha = 0.5) square(1);", "color(\"red\", alpha = 0/0) square(1);",
        "color(\"red\", alpha = \"s\") square(1);", "color([0.5, 0, 0], alpha = 12345.678) square(1);",
    ] + CSSColourNames.all.sorted().map { "color(\"\($0)\") square(1);" }
        + CSSColourNames.all.sorted().map { "color(\"\($0.uppercased())\") square(1);" }
}
