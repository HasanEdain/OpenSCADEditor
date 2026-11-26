// A call to a module that doesn't exist. OpenSCAD warns and draws nothing
// for it; the cube beside it still draws.

notAModule(3); // expect: WARNING (unknown module)
cube(1);
