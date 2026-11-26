// rotate by exact multiples of 90 degrees. The matrices should hold exact
// 0, 1 and -1, with no tiny rounding residue.

rotate([0, 0, 90]) cube([3, 1, 1]);
translate([6, 0, 0]) rotate([0, 0, 180]) cube([3, 1, 1]);
translate([12, 0, 0]) rotate([0, 0, 270]) cube([3, 1, 1]);
translate([0, 6, 0]) rotate([90, 0, 0]) cube([3, 1, 1]);
