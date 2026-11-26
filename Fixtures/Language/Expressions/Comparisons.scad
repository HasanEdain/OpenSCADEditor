// Comparison operators on numbers.

assert(1 < 2);
assert(!(2 < 2));
assert(2 <= 2);
assert(3 > 2);
assert(!(2 > 2));
assert(2 >= 2);
assert(2 == 2);
assert(2 != 3);

// Comparisons bind looser than arithmetic.
assert(1 + 1 == 2);
assert(2 * 3 > 5);

cube(1);
