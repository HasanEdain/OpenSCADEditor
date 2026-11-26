// Parameters in /* [Section] */ groups: a caption from the comment above,
// a [Hidden] section, and a variable after the first module, which is not
// a parameter at all.

/* [Body] */
// Outer width of the body
width = 20;
depth = 10;

/* [Lid] */
lidHeight = 3;

/* [Hidden] */
clearance = 0.2;

module body() {
    cube([width, depth, 5]);
}

afterModule = 7;

body();
translate([0, 0, 5]) cube([width, depth, lidHeight + clearance]);
