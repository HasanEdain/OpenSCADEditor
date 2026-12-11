// features: import-function
// import() as a function: a JSON file's value, beside this file.
shelf = import("ImportJSON.json");
assert(shelf.name == "shelf");
assert(shelf.count == 3);
assert(shelf.sizes == [10, 20.5]);
assert(shelf.open == true);
assert(is_undef(shelf.label));
assert(shelf.part.depth == 2);
cube(1);
