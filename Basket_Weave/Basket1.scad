include <BOSL2/std.scad>
include <diag_weave_vnf.scad>
include <weave_open.scad>

show_profile = false;  //[true,false]

/* [Weave] */
// Which weave. "diag" is the original diag_weave_vnf tile; the rest are generated.
weave = "twill";  // [diag, plain, twill, herringbone, basket]
// How much open space. 0 closes the weave up; higher is airier. Each hole is this fraction of a cell, squared. No effect on "diag".
openness = 0.35;  // [0.05:0.05:0.65]
// Segments per ramp where a strand climbs over its neighbour. 1 is a straight ramp, as diag_weave_vnf uses.
ramp_steps = 1;  // [1:1:8]

/* [Profile] */
r_base = 75;
shape = [1.5,1.1,1];
tex_size = [15,15];

r_top = shape.x * r_base;
bulge = shape.y * r_base;
z_top = shape.z * r_base;

$fn = 64;
floor = 2;

//bez =[[r_base,0], [bulge,z_top/2], [bulge,2*z_top/3],  [r_top,z_top]];

bez =[[75, 0], [103.488, 14.154], [125.489, 43.649], [118.123, 65.5]];


path = bezpath_curve(bez, splinesteps = 256);

// The draft for the chosen weave; undef means use the original diag tile.
draft = weave == "plain"       ? wo_plain_draft
      : weave == "twill"       ? wo_twill_draft(2,2)
      : weave == "herringbone" ? wo_herringbone_draft(2,2,4)
      : weave == "basket"      ? wo_basket_draft(2)
      :                          undef;

tex = is_undef(draft)
    ? diag_weave_vnf
    : weave_open_vnf(draft, w = 1 - openness, steps = ramp_steps);

// A tile's aspect is its shape in strands. The herringbone draft is 8 columns
// by 4 rows, so its tile has to be twice as wide as it is tall or the strands
// come out stretched. Derived, so a new draft cannot disagree with it.
asp = is_undef(draft) ? 1 : len(draft[0]) / len(draft);

echo(str(weave, ": tile is ", len(tex[0]), " vertices / ", len(tex[1]),
         " faces   (diag_weave_vnf is 36 / 32)"));

if (show_profile) {
    debug_bezier(bez);
} else {
    cyl(r = r_base + 1.5, h = floor, rounding1 = 1, teardrop = true, $fn = 144,anchor = BOT);
    //up(1) rotate_sweep(path,180, texture = diag_weave_vnf, tex_reps = tex_reps, tex_depth = -1.5);
    up(2.75) rotate_sweep(path, caps=true, texture=tex, angle=360,
             tex_size=[tex_size.x * asp, tex_size.y],
             convexity=12, tex_depth=5);
}

/*  */