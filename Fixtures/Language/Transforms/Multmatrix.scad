$fn=20;

sideLength=40;


// Lean the cube along +X: each point's x moves by 0.5 × its z.
	multmatrix([
		[1, 0, 0.5, 0],
		[0, 1, 0,   0],
		[0, 0, 1,   0]]) {
		cube(sideLength,true);
}