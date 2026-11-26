// A 0.01 mm shell: a cube minus a cube 0.02 mm smaller, both centred.

difference() {
    cube(10, center = true);
    cube(9.98, center = true);
}
