/* Block comments: one spanning several lines,
   one inside a line of code, an empty one, and one
   that shows block comments don't nest. */

x = 1 /* + 10 */ + 2;
assert(x == 3);

y = /**/ 4;
assert(y == 4);

/* Block comments don't nest: the first close ends it. /* */
z = 5;
assert(z == 5);

/*
z = 6;
*/
assert(z == 5);

cube(1);
