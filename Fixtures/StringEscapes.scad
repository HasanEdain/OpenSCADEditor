// String escapes: \" \\ \n \t \r, and \x, \u, \U with hex digits.

assert("\"" == chr(34));
assert("\\" == chr(92));
assert("\n" == chr(10));
assert("\t" == chr(9));
assert("\r" == chr(13));

// \x takes two hex digits, \u four, \U six.
assert("\x41" == chr(65));
assert("\u00E9" == chr(233));
assert("\U01F600" == chr(128512));

// Each escape is one character.
assert(len("a\"b") == 3);
assert(len("a\\b") == 3);
assert(len("a\nb") == 3);
assert(len("a\tb") == 3);

// A single quote needs no escape.
assert("'" == chr(39));

cube(1);
