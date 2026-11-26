// Faces 1e-9, 1e-6 and 1e-4 apart: in each, a cutter's top sits that far
// above the cube's top face.
//
// The gap is its own translate, not added to a size: OpenSCAD writes node
// values to 6 significant digits, so 2 + 1e-9 would be written as 2, while
// 1e-09 on its own survives.

module notch(gap) {
    difference() {
        cube(4);
        translate([1, 1, 2]) translate([0, 0, gap]) cube(2);
    }
}

notch(1e-9);
translate([6, 0, 0]) notch(1e-6);
translate([12, 0, 0]) notch(1e-4);
