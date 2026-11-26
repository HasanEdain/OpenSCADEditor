// Strings holding non-ASCII text: an accented letter and an emoji.

// Length counts characters, not bytes.
assert(len("é") == 1);
assert(len("café") == 4);
assert(len("😀") == 1);

// Each character's code is its Unicode code point.
assert(ord("é") == 233);
assert(ord("😀") == 128512);
assert(chr(233) == "é");

cube(1);
