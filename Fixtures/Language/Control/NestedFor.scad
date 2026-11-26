// A for inside a for, and the same grid from one for with two variables.

for (i = [0:1])
    for (j = [0:2])
        translate([i * 2, j * 2, 0])
            cube(1);

for (i = [0:1], j = [0:2])
    translate([i * 2 + 6, j * 2, 0])
        cube(1);
