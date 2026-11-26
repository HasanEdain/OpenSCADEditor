// if, if/else, and an else-if chain.

x = 3;

// A true condition draws its body.
if (x > 2)
    cube(1);

// A false condition with no else draws nothing.
if (x > 5)
    translate([0, 0, 10]) cube(1);

// if/else takes the else branch.
if (x < 2)
    translate([3, 0, 0]) sphere(1);
else
    translate([3, 0, 0]) cube(1);

// An else-if chain takes the first true branch.
if (x < 1)
    translate([6, 0, 0]) cube(3);
else if (x < 5)
    translate([6, 0, 0]) cube(2);
else
    translate([6, 0, 0]) cube(1);
