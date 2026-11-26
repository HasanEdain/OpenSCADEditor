// One missing semicolon. OpenSCAD reports it on the line where the parse
// fails, the line after the missing ';'.

x = 1
cube(x); // expect: ERROR (the parse fails here)
