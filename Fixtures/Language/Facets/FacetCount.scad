// $fn sets the number of fragments directly, whatever the size.

sphere(r = 1, $fn = 8);
translate([5, 0, 0]) sphere(r = 1, $fn = 32);
translate([0, 25, 0]) sphere(r = 10, $fn = 8);
translate([25, 25, 0]) sphere(r = 10, $fn = 32);

translate([0, -10, 0]) cylinder(h = 1, r = 1, $fn = 8);
translate([25, -10, 0]) cylinder(h = 1, r = 10, $fn = 8);
