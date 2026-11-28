// A module definition may end the file without a body: OpenSCAD 2026.10.31
// accepts it as an empty module. Only at the end; inside braces it is an
// error. The cube comes first, as anything after would be the body.
cube(1);
module unfinished(size = 10)
