$fs = 0.5;
$fa = 1;

dim = [90, 60.5, 4];
edgeR = 1.5;
cornerR = 20;

//module side() {
translate([cornerR,edgeR]) sphere(edgeR);
translate([dim.x - edgeR,edgeR]) sphere(edgeR);
translate([dim.x - edgeR,dim.y - edgeR]) sphere(edgeR);
translate([edgeR,dim.y - edgeR]) sphere(edgeR);
translate([edgeR,cornerR]) sphere(edgeR);

translate([cornerR, cornerR])
    rotate(180)
    rotate_extrude(a=90)
        translate([cornerR-edgeR,0])
            circle(edgeR);

//}

*hull() {
translate([0,0,edgeR]) side();
translate([0,0,dim.z - edgeR]) side();
}