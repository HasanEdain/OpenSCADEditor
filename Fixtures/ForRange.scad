// for over a range: one cube per step.

for (i = [0:3])
    translate([i * 2, 0, 0])
        cube(1);

// A range with a step.
for (i = [0:2:4])
    translate([i * 2, 3, 0])
        cube(1);
