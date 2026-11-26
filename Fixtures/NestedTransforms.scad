$fn=20;

sideLength=40;
xScale=1.1;
yScale=1.5;
zScale=2.0;


rotate([0,45,0]) {
	scale([xScale,yScale,zScale]){
		cube(sideLength,true);
	}
}
