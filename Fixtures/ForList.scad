// for over a list: one cube per element, sized by it.

sizes = [1, 2, 3];

for (s = sizes)
    translate([s * s, 0, 0])
        cube(s);

// A list of vectors, used as positions.
for (p = [[0, 6, 0], [3, 6, 0]])
    translate(p)
        cube(1);
