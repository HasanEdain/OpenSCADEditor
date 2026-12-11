// features: import-function
// import() of a file that isn't there: a warning, and undef.
shelf = import("Missing.json"); // expect: WARNING
assert(is_undef(shelf));
cube(1);
