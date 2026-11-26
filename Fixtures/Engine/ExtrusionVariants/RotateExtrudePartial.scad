// rotate_extrude with an angle less than 360: a quarter ring.

rotate_extrude(angle = 90, $fn = 24)
    translate([5, 0])
        square([1, 2]);
