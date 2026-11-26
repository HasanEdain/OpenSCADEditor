// Faces 1e-9, 1e-6 and 1e-4 apart: in each, a cutter's top sits that far
// above the cube's top face.

module notch(gap) {
    difference() {
        cube(4);
        translate([1, 1, 2]) cube([2, 2, 2 + gap]);
    }
}

notch(1e-9);
translate([6, 0, 0]) notch(1e-6);
translate([12, 0, 0]) notch(1e-4);
