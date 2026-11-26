// A plate minus a 20 x 20 grid of cylinders: 400 holes in one difference.

difference() {
    cube([42, 42, 2]);
    for (i = [0:19], j = [0:19])
        translate([2 + i * 2, 2 + j * 2, -1])
            cylinder(h = 4, r = 0.5, $fn = 8);
}
