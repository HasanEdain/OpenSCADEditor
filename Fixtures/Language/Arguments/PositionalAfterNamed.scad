// An unnamed argument takes the next parameter not already named, so a
// name written first leaves its place to the argument after it.
function f(a, b, c) = [a, b, c];
assert(f(a = 1, 2) == [1, 2, undef]);
assert(f(2, b = 1, 3) == [2, 1, 3]);
assert(f(c = 9, 1, 2) == [1, 2, 9]);
module m(a, b) assert([a, b] == [1, 2]);
m(b = 2, 1);
cube(1);
