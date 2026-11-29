// A knob: a cylinder with grips cut round its edge, a hole through its
// centre, and a domed top. The refactorings' before-and-after case:
// top-level parameters, two modules with parameters, a loop variable
// and a local one.

$fn = 48;

height = 15;
radius = 15;
grip_count = 12;
grip_radius = 2.5;
hole_radius = 2;
dome_height = 3;
inset_height = 3;

// The children copied `count` times round the z axis, each moved out to `distance`.
module around(count, distance) {
    for (step = [0 : count - 1]) {
        angle = step * 360 / count;
        rotate([0, 0, angle]) translate([distance, 0, 0]) children();
    }
}

// A dome `rise` high over a disc of radius `base`: the upper half of a squashed sphere.
module dome(base, rise) {
    intersection() {
        scale([1, 1, rise / base]) sphere(r = base);
        cylinder(h = rise, r = base);
    }
}

difference() {
    union() {
        cylinder(h = height, r = radius);
        translate([0, 0, height]) dome(radius, dome_height);
    }
    around(grip_count, radius) cylinder(h = 3 * height, r = grip_radius, center = true);
    cylinder(h = 3 * height, r = hole_radius, center = true,$fn=6);
	cylinder(h = inset_height, r = hole_radius*2, center = true,$fn=6);
	
}
