// How echo prints each kind of value.

// Numbers, including exponents, negative zero and the infinities.
echo(1, 0.1, 2.5e20, -0, 1 / 0, -1 / 0);

// Strings are quoted, but not escaped.
echo("plain", "a \"quote\"", "tab\there", "café");

// Vectors, nested and empty; undef and the booleans.
echo([1, [2, "x"], []], undef, true, false);

// Ranges, with and without a step.
echo([0 : 3], [0 : 0.5 : 2]);

// A function literal prints as its code.
echo(function (x) x + 1);

cube(1);
