include<BOSL2/std.scad>

dia = 105;
lift = 25;
post_dia = 0;


zrot_copies(n = 5)  
    cuboid([dia/2, 3, lift], rounding = 5, edges = "Y", 
        clip_angle = 50, except = LEFT, anchor = LEFT+BOT);
    
