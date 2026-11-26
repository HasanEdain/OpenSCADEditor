// A recursive function, and one that walks a list by index.

function factorial(n) = n <= 1 ? 1 : n * factorial(n - 1);

assert(factorial(0) == 1);
assert(factorial(1) == 1);
assert(factorial(5) == 120);

function sum(v, i = 0) = i >= len(v) ? 0 : v[i] + sum(v, i + 1);

assert(sum([]) == 0);
assert(sum([4]) == 4);
assert(sum([1, 2, 3, 4]) == 10);

cube(1);
