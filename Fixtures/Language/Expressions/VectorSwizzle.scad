// features: vector-swizzle
// Member letters on a vector: x y z w or r g b a, one giving an element,
// two to four a vector of them, every letter from the same set.
v = [1, 2, 3, 4];
assert(v.w == 4 && v.r == 1 && v.a == 4);
assert(v.xy == [1, 2] && v.zyx == [3, 2, 1] && v.xxxx == [1, 1, 1, 1]);
assert(v.rgba == v && v.ra == [1, 4]);
// Five letters, or both sets mixed, are undef.
assert(v.xyzwx == undef && v.xr == undef);
// A letter past the end is undef alone, an undef element in a vector.
assert([1].y == undef && [1].yx == [undef, 1]);
// Swizzles chain like any member.
assert(v.zyx.zyx == [1, 2, 3] && v.xy.y == 2);
cube(1);
