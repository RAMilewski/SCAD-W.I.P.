include <BOSL2/std.scad>


$fn = 72;

panel = [220, 200, 2];
z = panel.z +.1;

btn = [12.15, 12.15, z];

display = [71.6, 24.5, z];
disp_mount = [75, 31];

bar = [14, 130, z];

diffuser = [20, 150, z/2];

font = "Arial Black";

x1 = 20;
x2 = 40;
x3 = 50;
x4 = 50;





//right(x1) yrot(180)
diffuser(); 
right(40) diffuser_cover();

//diffuser_cover();





module panel() {
    diff() {
        down(z)
        color_this("white") cuboid(panel, rounding = 10, edges = "Z"){
            
            right(x1) tag("remove") cuboid(bar) //Depth Display
                ycopies(n = 2, spacing = diffuser.y - 10) cyl(z,1.5);
                
            right(x2) ycopies(n = 3, l = 100) tag("remove") cuboid(btn);
            
            left(x4) back(0) tag("remove") cuboid(display)
                grid_copies(n = [2,2], spacing = disp_mount) cyl(z,1.5);
                
            left(x4) fwd(50) xcopies(n = 2, l = 70) tag("remove") cuboid(btn);
            
            left(x4) back(60) tag("remove") servo();  //Sub model
            
            // Panel Text ********************
            recolor("black") tag("keep") position(TOP) up(0.1){
                
                back(80) text3d("USS Gilbert", 0.6, 12, font, 
                    atype = "baseline", anchor = TOP);
                
                left(x4) back(35) text3d("Inclinometer",0.6, 5, font,
                        atype = "ycenter", anchor = TOP);
                        
                left(x4) fwd(25) text3d("Ship Status",0.6, 5, font,
                    atype = "ycenter", anchor = TOP);
                        
                left(x4) fwd(50) text3d("- Speed +", 0.6, 7, font, 
                    atype = "ycenter", anchor = TOP);
                    
                right(x1) fwd(80) text3d("Sea Depth",0.6, 5, font,
                        atype = "ycenter", anchor = TOP);
                        
                right(x3) back(50) text3d("Up Bubble",0.6, 5, font,
                        atype = "ycenter", anchor = TOP+LEFT);
                        
                right(x3) back(0) text3d("Zero Bubble",0.6, 5, font,
                        atype = "ycenter", anchor = TOP+LEFT);
                        
                right(x3) fwd(50) text3d("Down Bubble",0.6, 5, font,
                        atype = "ycenter", anchor = TOP+LEFT);
                        
                
            }
        }
    }
}
 
 
 
 
 
 
 
 
 
 
 module servo(){
     cyl(z,6.1){
        left(6.5) cyl(z,3);
        left(5.375) xcopies(n = 2, l = 28) cyl(z,1.375);
     }
 }
 
 module servoTest() {
     diff() {
         cuboid([70,30,panel.z], rounding = 10, edges = "Z"){
             left(20) tag("remove") cuboid(btn);
             right(20) tag("remove") servo();
         }
     }
            
 }

module diffuser() {
    diff() {
        cuboid(diffuser, rounding = 3, edges = "Z"){
            ycopies(n = 2, spacing = diffuser.y - 10)
                tag("remove") cyl(z, 1.5);
            xcopies(n = 2, spacing = bar.x - 2)
                position(TOP) cuboid([1,diffuser.y-25, 2], 
                    rounding = -1, edges = BOT, anchor = BOT);
        }
    }
}

module diffuser_cover() {
    diff(){
        cuboid(diffuser, rounding = 3, edges = "Z"){
            ycopies(n = 2, spacing = diffuser.y - 10)
                tag("remove") cyl(z, 1.5);
                position(TOP) cuboid([bar.x-5,diffuser.y-25, 1], 
                    rounding = -1, edges = BOT, anchor = BOT);
        }
    }
}



   