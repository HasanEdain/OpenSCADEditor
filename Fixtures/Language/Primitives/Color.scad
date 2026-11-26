$fn=20;

sideLength=40;

//Text  color
color("orange"){
	cube(sideLength,true);
}

//Text color with alpha
translate([sideLength*1.5,0,0]) {
	color("orange", 0.5) {
		cube(sideLength,true);
	}
}

//RGB vector
translate([sideLength*3,0,0]) {
	color([1,0,0.5]) {
		cube(sideLength,true);
	}
}

//RGB Vector with alpha
translate([sideLength*4.5,0,0]) {
	color([1,0,0.5,0.5]) {
		cube(sideLength,true);
	}
}

//Hex color
translate([sideLength*6,0,0]) {
	color("#00FFFF") {
		cube(sideLength,true);
	}
}

//Hex color with alpha
translate([sideLength*7.5,0,0]) {
	color("#00FFFF88") {
		cube(sideLength,true);
	}
}

//Short Hex color
translate([sideLength*9,0,0]) {
	color("#0FA") {
		cube(sideLength,true);
	}
}

//Short Hex color with alpha
translate([sideLength*10.5,0,0]) {
	color("#0FA8") {
		cube(sideLength,true);
	}
}