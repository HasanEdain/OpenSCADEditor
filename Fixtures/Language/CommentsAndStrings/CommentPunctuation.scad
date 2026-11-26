// Comments holding punctuation the lexer must not act on.

x = 1;

// A line comment with } ) ] { ( [ ; and a lone " quote.
// A line comment with a lone ' quote.
// A line comment with a block opener: /*
/* A block comment with } ) ] { ( [ ; " ' and a line opener: // */

assert(x == 1);

cube(1);
