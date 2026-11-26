// The lowest $fn values: 3 and 5, and 2, below the minimum of 3.

cylinder(h = 1, r = 2, $fn = 3);
translate([6, 0, 0]) cylinder(h = 1, r = 2, $fn = 5);
translate([12, 0, 0]) cylinder(h = 1, r = 2, $fn = 2);

translate([0, 6, 0]) sphere(r = 2, $fn = 3);
translate([6, 6, 0]) sphere(r = 2, $fn = 5);
