// square: a scalar size, a vector size, and centred.

square(3);

translate([5, 0])
    square([4, 2]);

translate([12, 0])
    square([4, 2], center = true);
