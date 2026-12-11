// features: object-function
// object() and has_key() given what they can't take: a warning, and undef.
assert(is_undef(object(5))); // expect: WARNING
assert(is_undef(object([["a", 1], 5]))); // expect: WARNING
assert(is_undef(object([[5, 1]]))); // expect: WARNING
assert(is_undef(object([[]]))); // expect: WARNING
assert(is_undef(object([["a", 1, 2]]))); // expect: WARNING
assert(is_undef(has_key(object(a = 1)))); // expect: WARNING
assert(is_undef(has_key([1], "a"))); // expect: WARNING
cube(1);
