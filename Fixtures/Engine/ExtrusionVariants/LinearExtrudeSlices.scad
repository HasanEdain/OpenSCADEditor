// linear_extrude with twist and an explicit slice count.

linear_extrude(height = 10, twist = 90, slices = 3)
    square(4, center = true);
