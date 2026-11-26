// $fs: the longest a fragment's edge may be. $fa is set tiny so $fs
// decides; a small radius still gets at least 5 fragments.

$fa = 1;

sphere(r = 1, $fs = 2);
translate([5, 0, 0]) sphere(r = 1, $fs = 0.5);
translate([0, 25, 0]) sphere(r = 10, $fs = 2);
translate([25, 25, 0]) sphere(r = 10, $fs = 0.5);

translate([0, -10, 0]) cylinder(h = 1, r = 1, $fs = 2);
translate([25, -10, 0]) cylinder(h = 1, r = 10, $fs = 2);
