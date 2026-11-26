// The same post, written out three times: a target for extracting a
// module. Each copy uses the top-level `height`, a free variable the
// extracted module must take as a parameter (or read from outside).

height = 6;

translate([0, 0, 0]) cylinder(h = height, r = 1, $fn = 16);
translate([5, 0, 0]) cylinder(h = height, r = 1, $fn = 16);
translate([10, 0, 0]) cylinder(h = height, r = 1, $fn = 16);
