include <BOSL2/std.scad>
include <weaves/plain_vnf.scad>
include <BOSL2/turtle3d.scad>

$fn = 128;
    tex_size = 10;   // [1:1:40]   
    floor_fudge = 2; // [0:0.5:10]
 
    ring_scale = [0.92, 1.02, 1]; 
    yarn_d = 2.5;
    yarn_count = 5;
    
    bez =[[40.153, 0.172], [59.682, 16.534], [81.152, 44.099], [67.487, 67.374]];
    // Use Edit as Path to modify bez.
    

basket();

module basket() {
// asp, the aspect ratio of the weave is read from the vnf file.

    path = bezpath_curve(bez, splinesteps = 256);
    
    floor = [bez[0][0]+floor_fudge,undef,2];
    
    cyl(r = floor.x, h = floor.z, rounding1 = floor.z, teardrop = true, anchor = BOT)
    
    position(TOP) up(0.5) rotate_sweep(path, caps=true, texture = weave_vnf, angle=360, 
        tex_size=[tex_size * asp, tex_size], convexity=12, tex_depth=5);
    
    up(bez[3][1]+1.5) back(1) ropehandle(bez[3][0], ring_scale, yarn_d, yarn_count);
    }
    


module ropehandle(ring_r, ring_scale, yarn_d, yarn_count) {
    rope_r = 1;
    lay_mult = 7;  // lay length in rope diameters; ~7 is typical for real rope
    
    yarns = zrot_copies(n = yarn_count, r = yarn_d * rope_r, p = circle(yarn_d));
    rope  = union(yarns);
    assert(len(rope) == 1, "The yarns no longer merge into one contour.");
    
    
    rope_d    = 2 * max([for (p = rope[0]) norm(p)]);
    lay_len   = lay_mult * rope_d;
    lay_turns = max(1, round(2 * PI * ring_r / lay_len));
    path_pts  = ceil(lay_turns * 48);   // ~48 path samples per twist
    
    echo(lay_turns = lay_turns, lay_len = 2 * PI * ring_r / lay_turns);
    
    //circle(r=50);
    path = scale(ring_scale,turtle3d(["arcleft",ring_r,180,"arcup",6,90,
        "arcleft",ring_r,180,"arcup",6,90],
        state = move([9, -ring_r * ring_scale.y, 0])));
    
    *color("red") up(2) stroke(path, witdh = 2);
    
    xflip_copy() path_sweep(rope[0], path, $fn = path_pts, 
            twist = 360 * lay_turns);           
}

