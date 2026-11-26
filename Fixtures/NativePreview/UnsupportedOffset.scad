// A supported cube beside an extruded offset, which the native preview
// doesn't do. offset is 2D, so it is extruded to sit beside the cube.

cube(2);

translate([5, 0, 0])
    linear_extrude(1)
        offset(r = 0.5, $fn = 12)
            square(2);
