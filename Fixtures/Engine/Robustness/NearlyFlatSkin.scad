// Skins 1e-9, 1e-6 and 1e-4 thick: in each, a cutter's top stops that far
// below the cube's top face, so exact geometry leaves a skin over a closed
// void. A boolean that treats near-coplanar faces as ties may remove the
// thinner ones.
//
// The thickness is its own translate, not subtracted from a size: OpenSCAD
// writes node values to 6 significant digits, so 2 - 1e-6 would be written
// as 2, while -1e-06 on its own survives.

module skin(thickness) {
    difference() {
        cube(4);
        translate([1, 1, 2]) translate([0, 0, -thickness]) cube(2);
    }
}

skin(1e-9);
translate([6, 0, 0]) skin(1e-6);
translate([12, 0, 0]) skin(1e-4);
