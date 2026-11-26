// linear_extrude with scale: uniform, and a different factor per axis.

linear_extrude(height = 10, scale = 0.5)
    square(4, center = true);

translate([8, 0, 0])
    linear_extrude(height = 10, scale = [1, 0.25])
        square(4, center = true);
