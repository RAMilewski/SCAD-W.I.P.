include <BOSL2/std.scad>

$export_name = "SignMount";

l = 100;
r = 10;
gap = 4.7;
depth = 1.5;

$fn =72;
theta = 180/$fn;

left_half() diff() {
    zrot(theta) cyl(l,r) 
        zrot_copies([45,-45]) position(LEFT) 
           tag("remove") cuboid([gap * depth, gap, l], anchor= LEFT, 
                chamfer = gap/4, edges = "Z", except = LEFT);
}
cuboid([4,r*2,l], anchor = LEFT);