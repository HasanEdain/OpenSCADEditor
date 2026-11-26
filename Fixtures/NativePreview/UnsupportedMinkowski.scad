// A supported cube beside a minkowski, which the native preview doesn't do.

cube(2);

translate([5, 0, 0])
    minkowski() {
        cube(2);
        sphere(0.5, $fn = 12);
    }
