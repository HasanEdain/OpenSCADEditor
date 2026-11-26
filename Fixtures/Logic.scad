// Logical operators on booleans.

assert((true && true) == true);
assert((true && false) == false);
assert((false || true) == true);
assert((false || false) == false);
assert(!false == true);
assert(!true == false);

// && binds tighter than ||.
assert((true || false && false) == true);

// Logical operators bind looser than comparisons.
assert(1 < 2 && 3 < 4);

cube(1);
