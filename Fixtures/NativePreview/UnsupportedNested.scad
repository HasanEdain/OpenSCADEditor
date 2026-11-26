// One unsupported operation, a hull, nested inside a transform whose other
// children are supported. Only the hull should be marked unsupported.

translate([0, 0, 2]) {
    cube(1);
    translate([3, 0, 0]) sphere(1, $fn = 12);
    translate([6, 0, 0])
        hull() {
            cube(1);
            translate([2, 0, 0]) cube(1);
        }
}
