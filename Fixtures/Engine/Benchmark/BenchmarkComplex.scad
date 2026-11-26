// One realistic part with many pieces and operations: a closed, vented box
// with screw bosses inside, a perforated top, slotted vents in both long
// walls, a round opening in the top, and a rotate-extruded rim around the
// opening. Every piece overlaps the one it joins, so no faces merely touch
// (those cases live in Robustness). Sized to be the benchmark's heavy model.

width = 120;
depth = 80;
height = 30;
wall = 2;
bossRadius = 3.5;
screwRadius = 1.4;
bossesAlongWidth = 2;
ventWidth = 2;
ventHeight = 12;
ventPitch = 5;
ventCount = 18;
holeRadius = 1.6;
holePitch = 6;
holeColumns = 14;
holeRows = 8;
openingRadius = 12;
rimWidth = 2.5;
rimHeight = 4;
overlap = 0.5;

$fn = 48;

module shell() {
    difference() {
        cube([width, depth, height]);
        translate([wall, wall, wall])
            cube([width - 2 * wall, depth - 2 * wall, height - 2 * wall]);
    }
}

// A row of slots through one long wall, starting at y.
module ventRow(y) {
    for (i = [0:ventCount - 1])
        translate([15 + i * ventPitch, y, (height - ventHeight) / 2])
            cube([ventWidth, wall + 2, ventHeight]);
}

module vents() {
    ventRow(-1);
    ventRow(depth - wall - 1);
}

// A grid of round holes through the top, clear of the opening.
module perforation() {
    left = (width - (holeColumns - 1) * holePitch) / 2;
    front = (depth - (holeRows - 1) * holePitch) / 2;
    for (column = [0:holeColumns - 1], row = [0:holeRows - 1]) {
        x = left + column * holePitch;
        y = front + row * holePitch;
        if (norm([x - width / 2, y - depth / 2]) > openingRadius + rimWidth + holePitch)
            translate([x, y, height - wall - 1])
                cylinder(h = wall + 2, r = holeRadius);
    }
}

module opening() {
    translate([width / 2, depth / 2, height - wall - 1])
        cylinder(h = wall + 2, r = openingRadius);
}

// A boss reaches into the floor and the top.
module boss() {
    difference() {
        translate([0, 0, wall - overlap])
            cylinder(h = height - 2 * wall + 2 * overlap, r = bossRadius);
        translate([0, 0, wall]) cylinder(h = height, r = screwRadius);
    }
}

module bosses() {
    inset = wall + bossRadius - 1;
    step = (width - 2 * inset) / (bossesAlongWidth - 1);
    for (i = [0:bossesAlongWidth - 1], y = [inset, depth - inset])
        translate([inset + i * step, y, 0]) boss();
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
    perforation();
    opening();
}
