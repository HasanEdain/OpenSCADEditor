// A variable assigned inside a for body belongs to that iteration.

x = 1;

for (i = [0:1]) {
    x = i * 10;
    assert(x == i * 10);
    translate([i * 3, 0, 0]) cube(1);
}

assert(x == 1);
