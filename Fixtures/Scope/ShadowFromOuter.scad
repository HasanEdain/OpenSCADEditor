// A name that hides another, its own value made from the one it hides.

size = 2;

// A let's argument reads the outer size.
grown = let(size = size + 1) size;
assert(grown == 3);

// A parameter's default reads the outer size.
function part(size = size) = size;
assert(part() == 2);

// An assignment in a body reads the parameter it hides.
function doubled(scale) = let(scale = scale * 2) scale;
module twice(scale) {
    scale = scale * 2;
    assert(scale == 6);
}
twice(3);
assert(doubled(3) == 6);

cube(1);
