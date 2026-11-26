// scale with one negative factor: a mirror image, which flips the winding of
// every face.

scale([-1, 1, 1])
    translate([1, 0, 0]) cube([3, 2, 1]);
