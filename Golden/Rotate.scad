$fn=20;

sideLength=40;
xAngle = 15;
yAngle=35;
zAngle=45;

rotate([xAngle,yAngle,zAngle]){
	cube(sideLength,true);
}