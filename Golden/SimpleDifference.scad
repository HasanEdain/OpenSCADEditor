$fn=100;

cylinderHeight=40;
radius = 10;

cubeSideLength=30;

difference(){
	cube(cubeSideLength,true);
	cylinder(cylinderHeight,radius,radius,true);
}