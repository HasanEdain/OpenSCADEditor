// A cube minus a cylinder of exactly the same height: the cylinder's ends
// lie in the cube's top and bottom faces.

difference() {
    cube([10, 10, 5]);
    translate([5, 5, 0])
        cylinder(h = 5, r = 2, $fn = 24);
}
