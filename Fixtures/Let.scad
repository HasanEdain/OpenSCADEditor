// let() in a function and in an expression.

// In a function body.
function squareArea(side) = let(s = side * side) s;
assert(squareArea(3) == 9);

// In an expression; later bindings see earlier ones.
x = let(a = 2, b = a + 1) a * b;
assert(x == 6);

// A let binding shadows an outer name only inside the let.
a = 10;
y = let(a = 1) a + 1;
assert(y == 2);
assert(a == 10);

cube(1);
