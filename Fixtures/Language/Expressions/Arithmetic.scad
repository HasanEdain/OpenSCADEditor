// Arithmetic operators and their precedence.

assert(7 + 2 == 9);
assert(7 - 2 == 5);
assert(7 * 2 == 14);
assert(7 / 2 == 3.5);
assert(7 % 3 == 1);
assert(-7 % 3 == -1);

// * / % bind tighter than + -.
assert(1 + 2 * 3 == 7);
assert(10 - 6 / 2 == 7);
assert(1 + 7 % 3 == 2);

// Operators of equal precedence group left to right.
assert(10 - 4 - 3 == 3);
assert(12 / 3 / 2 == 2);

// Parentheses override precedence.
assert((1 + 2) * 3 == 9);

// ^ binds tighter than * and unary minus, and groups right to left.
assert(2 ^ 3 == 8);
assert(2 * 3 ^ 2 == 18);
assert(-2 ^ 2 == -4);
assert(2 ^ 3 ^ 2 == 512);
assert(2 ^ -1 == 0.5);

cube(1);
