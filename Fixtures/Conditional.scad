// The ? : conditional, including one nested inside another.

a = 5;

assert((a > 3 ? 1 : 2) == 1);
assert((a < 3 ? 1 : 2) == 2);

// A conditional nested in the false branch.
size = a < 3 ? "small" : a < 10 ? "medium" : "large";
assert(size == "medium");

cube(1);
