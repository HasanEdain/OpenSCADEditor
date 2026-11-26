// Unary minus on a number, a variable, and a parenthesized expression.

a = 4;

assert(-3 + 5 == 2);
assert(-a == -4);
assert(-(a + 1) == -5);
assert(- -a == 4);

// Unary minus binds tighter than binary * and -.
assert(-a * 2 == -8);
assert(2 - -a == 6);

cube(1);
