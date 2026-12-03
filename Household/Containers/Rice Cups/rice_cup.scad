include <BOSL2/std.scad>


$fn = 64;
ml = 180;
dia = 60;
h = ml * 1000 / (PI * (dia/2)^2);
wall = 1.5;


diff() {
    cyl(h+3, (dia + wall * 2)/2, chamfer1 = 3) {
        up(3.1) tag("remove") cyl(h, dia/2){
            tag("keep") zcopies(n=3, spacing = h/4) 
                zscale(1.5) torus(0.3+dia/2, wall/2);
        }
        up(2) tag("remove") zrot_copies(n=15, r = dia/2+wall) 
            cyl(h = h-5, d = wall, rounding = wall /2);
    }
    
}