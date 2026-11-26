// A function, called in an assert and in a shape's arguments.

function double(x) = x * 2;
function area(width, depth = 2) = width * depth;

assert(double(3) == 6);
assert(double(double(1)) == 4);
assert(area(3) == 6);
assert(area(depth = 4, width = 3) == 12);

cube([double(1), area(1), 1]);
