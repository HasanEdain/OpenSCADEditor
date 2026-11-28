// When echoes print: an echo in an assignment's value prints before any
// statement runs, since assignments are evaluated first; then statements
// print in order, a loop once per pass and a module each time it is called.

function twice(n) = echo(n = n) 2 * n;

module part(label) {
    echo(label);
    cube(1);
}

echo("first statement");
for (i = [1 : 3]) echo(i = i);
part("left");
translate([2, 0, 0]) part("right");

// An echo with a child runs the child too.
echo("before the cube") translate([4, 0, 0]) cube(1);

total = echo("assigned") twice(3);
echo(total = total);
