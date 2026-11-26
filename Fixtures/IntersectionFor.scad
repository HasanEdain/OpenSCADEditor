// intersection_for: the part common to every iteration.

intersection_for (a = [0:30:60])
    rotate([0, 0, a])
        cube([10, 10, 2], center = true);
