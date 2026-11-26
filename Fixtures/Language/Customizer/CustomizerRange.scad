// Slider annotations: [max] alone, [min:max], and [min:step:max], with a
// negative minimum and a fractional step.

length = 30; // [100]
width = 10; // [5:50]
height = 4; // [0:2:20]
tilt = 0; // [-45:0.5:45]

rotate([tilt, 0, 0]) cube([length, width, height]);
