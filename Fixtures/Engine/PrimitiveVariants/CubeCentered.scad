// cube with a scalar size and with a vector size, each with
// center = true and center = false.

cube(2, center = false);
translate([5, 0, 0]) cube(2, center = true);
translate([0, 5, 0]) cube([3, 2, 1], center = false);
translate([5, 5, 0]) cube([3, 2, 1], center = true);
