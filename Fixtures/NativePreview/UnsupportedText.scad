// A supported cube beside extruded text, which the native preview doesn't
// do. The font is Liberation Sans, which ships with OpenSCAD, so the
// result doesn't depend on the fonts a machine has installed.

cube(2);

translate([5, 0, 0])
    linear_extrude(1)
        text("A", size = 4, font = "Liberation Sans");
