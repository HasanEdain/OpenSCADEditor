// One realistic part with many pieces and operations: a closed, vented box
// with screw bosses inside, a round opening in its top, and a
// rotate-extruded rim around the opening. Every piece overlaps the one it
// joins, so no faces merely touch (those cases live in Robustness).

width = 60;
depth = 40;
height = 25;
wall = 2;
bossRadius = 3;
screwRadius = 1.2;
ventWidth = 2;
ventCount = 8;
openingRadius = 10;
rimWidth = 2;
rimHeight = 3;
overlap = 0.5;

$fn = 32;

module shell() {
    difference() {
        cube([width, depth, height]);
        translate([wall, wall, wall])
            cube([width - 2 * wall, depth - 2 * wall, height - 2 * wall]);
        translate([width / 2, depth / 2, height - wall - 1])
            cylinder(h = wall + 2, r = openingRadius);
    }
}

module vents() {
    for (i = [0:ventCount - 1])
        translate([10 + i * 5, -1, height / 2 - 5])
            cube([ventWidth, wall + 2, 10]);
}

// A boss reaches into the floor and both walls beside it.
module boss() {
    difference() {
        translate([0, 0, wall - overlap])
            cylinder(h = height - 2 * wall + 2 * overlap, r = bossRadius);
        translate([0, 0, wall]) cylinder(h = height, r = screwRadius);
    }
}

module bosses() {
    inset = wall + bossRadius - 1;
    for (x = [inset, width - inset], y = [inset, depth - inset])
        translate([x, y, 0]) boss();
}

// The rim sinks into the top, around the opening.
module rim() {
    translate([width / 2, depth / 2, height - overlap])
        rotate_extrude()
            translate([openingRadius, 0])
                square([rimWidth, rimHeight + overlap]);
}

difference() {
    union() {
        shell();
        bosses();
        rim();
    }
    vents();
}
