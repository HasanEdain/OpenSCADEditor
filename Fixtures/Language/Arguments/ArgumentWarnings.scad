// OpenSCAD's warnings about a call's arguments: too many unnamed, a name
// that is no parameter, a name overriding an unnamed one, a name given
// twice. Built-in modules are checked as user modules are; `$` names are free.
module u(a, b) {}
u(1, 2, 3); // expect: WARNING
u(zzz = 1); // expect: WARNING
u(1, a = 2); // expect: WARNING
u(a = 1, a = 2); // expect: WARNING
cube(1, size = 2); // expect: WARNING
cube(zzz = 1); // expect: WARNING
hull(1) cube(1); // expect: WARNING
cube(1, $fn = 3);
module c() children(zzz = 1); // expect: WARNING
c() cube(1);
assert(true, "m", 3); // expect: WARNING
cube(1);
