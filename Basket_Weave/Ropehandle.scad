

module ropehandle(ringsize) {
    // include <BOSL2/turtle3d.scad>
    $fn = 64;
    
    yarn_d = 1;
    yarn_count = 5;
    rope_r = 1;
    
    ring_r   = ringsize;   // radius of the circle
    lay_mult = 7;     // lay length in rope diameters; ~7 is typical for real rope
    
    
    yarns = zrot_copies(n = yarn_count, r = yarn_d * rope_r, p = circle(yarn_d));
    rope  = union(yarns);
    assert(len(rope) == 1, "The yarns no longer merge into one contour.");
    
    // Lay length is measured along the rope, so turns = circumference / lay length.
    // rope_d is measured off the profile itself, so it stays right if yarn, count
    // or the 0.9 bundle radius change.
    rope_d    = 2 * max([for (p = rope[0]) norm(p)]);
    lay_len   = lay_mult * rope_d;
    lay_turns = max(1, round(2 * PI * ring_r / lay_len));
    path_pts  = ceil(lay_turns * 48);   // ~48 path samples per twist
    
    echo(lay_turns = lay_turns, lay_len = 2 * PI * ring_r / lay_turns);
    
    // path_sweep() rides the profile around the circle and twists it, which is what
    // lays the rope. The profile stays at the origin -- it is the point that follows
    // the path. Whole turns only: a closed sweep needs twist to be a multiple of
    // 360/symmetry, and symmetry = count is reachable only when count divides 360
    // (3,4,5,6,8,9,10,12...). At count = 7, 360/7 is not exactly representable and
    // the assert can never be satisfied, so leave symmetry at its default.
    
    //circle(r=50);
    path = xscale(0.85,turtle3d(["arcleft",ring_r,180,"arcup",5,90,"arcleft",ring_r,180,"arcup",5,90],state = move([7,-ring_r,0])));
    
    xflip_copy() path_sweep(rope[0], path, $fn = path_pts, 
            twist = 360 * lay_turns);           
}

