// $fa: the largest angle one fragment may span. $fs is set tiny so $fa
// decides; a small radius still gets at least 5 fragments.

$fs = 0.01;

sphere(r = 1, $fa = 30);
translate([5, 0, 0]) sphere(r = 1, $fa = 5);
translate([0, 25, 0]) sphere(r = 10, $fa = 30);
translate([25, 25, 0]) sphere(r = 10, $fa = 5);

translate([0, -10, 0]) cylinder(h = 1, r = 1, $fa = 30);
translate([25, -10, 0]) cylinder(h = 1, r = 10, $fa = 30);
