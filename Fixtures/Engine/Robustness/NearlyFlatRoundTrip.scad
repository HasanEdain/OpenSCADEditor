// A difference whose faces meet only after a rotation round trip. The cutter's
// top should land exactly on the cube's top, but rotating 45 degrees about X
// and back leaves it off by rounding.

difference() {
    cube(4);
    rotate([45, 0, 0]) rotate([-45, 0, 0])
        translate([1, 1, 2]) cube(2);
}
