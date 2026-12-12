include <BOSL2/std.scad>
include <BOSL2/screws.scad>
 
 
$fn = 64; 
inset = 5.14;
bot = 19;
back = 4;
remote = [21.5,44.5,122.5] + [1,1,0];

holder = remote + [6,4,0];
cutout = remote + [4,-2*inset+2,0];
handhold = holder - [0,0,holder.z/2];


diff() {
    cuboid(holder, rounding = 1) {
        tag("remove") up(2) left(1) cuboid(remote)
            screwhole();
        tag("remove") up(10) left(4) 
            cuboid(cutout, rounding = 10, edges = BOT, 
                except = [LEFT,RIGHT]);
        tag("remove") position(TOP) left(back) 
            #cuboid(handhold, rounding = handhold.x, 
                edges = RIGHT + BOT, anchor = TOP);
    }
}


module screwhole() {
    zcopies(n = 2, spacing = holder.z/2)
    position(RIGHT) yrot(-90)
    screw_hole("#6,1",head = "flat", counterbore = 1, anchor = "head_top");
}