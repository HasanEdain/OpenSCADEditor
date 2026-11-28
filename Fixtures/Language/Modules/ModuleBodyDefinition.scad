// A module's body may be any statement but `use`: here another module's
// definition, which belongs to the outer module's scope. Calling the outer
// module defines it and draws nothing (OpenSCAD 2026.10.31).
module outer() module inner() sphere(1);
outer();
cube(1);
