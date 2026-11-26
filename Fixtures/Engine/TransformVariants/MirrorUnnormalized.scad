// mirror by a vector that isn't unit length. [2, 0, 0] must give the same
// result as [1, 0, 0].

mirror([2, 0, 0])
    translate([1, 0, 0]) cube([3, 2, 1]);
translate([0, 5, 0])
    mirror([1, 0, 0])
        translate([1, 0, 0]) cube([3, 2, 1]);
