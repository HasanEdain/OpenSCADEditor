// Without vector-swizzle only x, y and z name elements; anything else,
// w and the colour letters among them, is undef, and says nothing.
v = [1, 2, 3, 4];
assert(v.x == 1 && v.z == 3);
assert(v.w == undef && v.r == undef && v.xy == undef);
cube(1);
