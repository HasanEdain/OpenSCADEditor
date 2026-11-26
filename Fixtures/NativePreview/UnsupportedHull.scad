// A supported cube beside a hull, which the native preview doesn't do.

cube(2);

translate([5, 0, 0])
    hull() {
        sphere(1, $fn = 12);
        translate([4, 0, 0]) sphere(1, $fn = 12);
    }
