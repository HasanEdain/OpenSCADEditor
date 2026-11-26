// A module that uses children(): all of them, one by index, and $children.

module row(expected) {
    assert($children == expected);
    for (i = [0:$children - 1])
        translate([i * 3, 0, 0])
            children(i);
}

row(expected = 1) cube(1);

translate([0, 5, 0])
    row(expected = 3) {
        cube(1);
        sphere(1);
        cylinder(h = 1, r = 1);
    }

// A module that draws all its children at once.
module raised() {
    translate([0, 0, 5])
        children();
}

translate([0, 10, 0])
    raised() {
        cube(1);
        translate([3, 0, 0]) cube(1);
    }
