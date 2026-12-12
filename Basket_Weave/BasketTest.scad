include <BOSL2/std.scad>
include <plain_open_vnf.scad>
include <ropehandle.scad>
include <BOSL2/turtle3d.scad>



show_profile = false;  //[true,false]

/* [Profile] */
r_base = 75;
shape = [1.5,1.1,1];
tex_size = [20,20];

r_top = shape.x * r_base;
bulge = shape.y * r_base;
z_top = shape.z * r_base;

// asp, the aspect ratio of the weave is read from the vnf file.

$fn = 64;
floor = 2;

//bez =[[r_base,0], [bulge,z_top/2], [bulge,2*z_top/3],  [r_top,z_top]];

bez =[[75, 0], [103.488, 14.154], [125.489, 43.649], [118.123, 65.5]];


path = bezpath_curve(bez, splinesteps = 256);

if (show_profile) {
    debug_bezier(bez);
} else {
    cyl(r = r_base + 1.5, h = floor, rounding1 = 1, teardrop = true, $fn = 144,anchor = BOT);
    //up(1) rotate_sweep(path,180, texture = diag_weave_vnf, tex_reps = tex_reps, tex_depth = -1.5);
    up(2.75) rotate_sweep(path, caps=true, texture=plain_open_vnf, angle=360,
             tex_size=[tex_size.x * asp, tex_size.y], convexity=12, tex_depth=5);
}

up(bez[3][1]) ropehandle(bez[3][0]);


/*  */