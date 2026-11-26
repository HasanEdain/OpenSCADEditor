// Skins 1e-9, 1e-6 and 1e-4 thick: in each, a cutter's top stops that far
// below the cube's top face, so exact geometry leaves a skin over the notch.
// A boolean that treats near-coplanar faces as ties may remove the thinner
// ones.

module skin(thickness) {
    difference() {
        cube(4);
        translate([1, 1, 2]) cube([2, 2, 2 - thickness]);
    }
}

skin(1e-9);
translate([6, 0, 0]) skin(1e-6);
translate([12, 0, 0]) skin(1e-4);
