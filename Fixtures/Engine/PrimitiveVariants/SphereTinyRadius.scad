// A sphere with a radius below 0.000001, beside a cube so the model isn't
// empty. OpenSCAD's mesh shows what the tiny sphere contributes.

cube(1);
translate([3, 0, 0]) sphere(r = 0.0000005, $fn = 24);
