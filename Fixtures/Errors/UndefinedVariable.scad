// A use of a variable that was never assigned. OpenSCAD warns, and the
// value is undef.

assert(is_undef(missing));
cube(missing + 1); // expect: WARNING (unknown variable)
cube(1);
