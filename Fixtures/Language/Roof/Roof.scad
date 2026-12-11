// features: roof
// roof(): a built-in module under the roof feature, over 2D children; an
// unknown method warns and uses "voronoi".
roof() square(4);
translate([6, 0, 0]) roof(method = "straight", convexity = 2) square(4);
translate([12, 0, 0]) roof("straight") square(4);
translate([18, 0, 0]) roof(method = "flat") square(4); // expect: WARNING
translate([24, 0, 0]) roof(method = 1) square(4); // expect: WARNING
