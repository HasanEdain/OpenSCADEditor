// features: object-function
// has_key(): whether an object has a member by that name, undef among them.
shelf = object(name = "shelf", label = undef);
assert(has_key(shelf, "name"));
assert(has_key(shelf, "label"));
assert(!has_key(shelf, "count"));
assert(!has_key(object(), ""));
cube(1);
