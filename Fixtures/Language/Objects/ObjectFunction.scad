// features: object-function
// object(): members named in the call, from [key, value] lists and from
// other objects, applied in the order written; [key] removes a member.
shelf = object(name = "shelf", count = 3);
assert(shelf.name == "shelf" && shelf["count"] == 3);
assert(shelf == object([["name", "shelf"], ["count", 3]]));
// A later value replaces an earlier one in its place.
assert(object(object(a = 1, b = 2), a = 9) == object(a = 9, b = 2));
// A removed member, given again, comes last.
assert(object([["a", 1], ["b", 2], ["a"], ["a", 3]]) == object(b = 2, a = 3));
assert(object() == object([]));
assert(len(object(c = 3, [["a", 1]], object(d = 4))) == 3);
cube(1);
