// roof() without the roof feature: OpenSCAD says it isn't enabled, then
// ignores it as an unknown module.
roof() square(4); // expect: WARNING
cube(1);
