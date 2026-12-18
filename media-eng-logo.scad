//parameters
include <media-eng-logo-params-lifetime.scad>;//include <media-eng-logo-params-aaron.scad>;//include <media-eng-logo-params-triviastar.scad>;

//parts: 0=all, 1=base, 2=gear, 3=shaft, 4-6=triangles, 7=medallion, 8=medallion text, 9=flare, 10=ring text, 11=name, 12=plaque
//optional profile params: ring_txt, name_txt, plaque, plate_snug, txt_depth, upright (see the lifetime profile)

up_ang = -atan(tan(28)/sin(80)); //direction of "up" within the gear plane once the trophy stands on its base

module gear(){
 difference(){
  union(){
	difference(){ //base circle and hole
		cylinder(h=height, r=ring_radius, $fn = res, center=true) ;
    cylinder(h=height+2, r=hole_radius, $fn = res, center=true);
    //HACK
    shaft(); //cut shaft out for strength
	}
	for (i = [0 : (cogs-1)]){	//loop cogs around
		hull() rotate(i*360/cogs, [0,0,1])
      translate([ring_radius, 0, 0]){
        cube ([cog_base, cog_base_width, cog_height], center=true);
        translate([cog_length, 0, 0]) cube ([.1, cog_tip_width, tip_height], center=true);
		}
	}
  }
  if (!is_undef(ring_txt)) ring_text(true); //cogs reach under the text too
 }
}

module flare(){
  	difference(){ //base circle and hole
  		translate([0,0,-height/2]) cylinder(h=height+cog_flare/2, r=ring_radius-cog_flare_buffer[0], $fn = res); //raised on the front only, back stays flush with the bed
      cylinder(h=height+2, r=hole_radius+cog_flare_buffer[1], $fn = res, center=true);
      shaft(); //cut shaft out for strength
      if (!is_undef(ring_txt)) ring_text(true);
	}
}

module ring_text(cut){ //curved text inlaid into the front face of the flare, centered on top
  r = (ring_radius - cog_flare_buffer[0] + hole_radius + cog_flare_buffer[1]) / 2;
  step = ring_txt_size * 0.836 / r * 180 / PI; //Menlo advance width is 0.836 x size
  n = len(ring_txt);
  translate([0, 0, (height+cog_flare)/2 - ring_txt_depth]) linear_extrude(height = ring_txt_depth + (cut ? .01 : 0))
    for (i = [0:n-1]) rotate(up_ang + ((n-1)/2 - i)*step) translate([r - ring_txt_size/2, 0]) rotate(-90)
      text(text = ring_txt[i], font = fnt, size = ring_txt_size, halign = "center");
}

module tri_body(ratio, h) minkowski(){
    cylinder(d=ring_radius*ratio, h=h, $fn=3); //triangle
    cylinder(d=ring_radius/8, h=0.1, $fn = res); //round corners
}

tri_floor = 1.2; //the inner triangles sit on this much of the outer one, so the back shows only the outer triangle

module triangle(ratio, hratio, inner, lift=0){ //inner: ratio of the next triangle in, pocketed down to the floor
    difference(){
      translate([0,0,lift]) tri_body(ratio, height*hratio - lift);
      translate([0,0,height/2]) shaft(); //remove shaft
      if (inner) translate([0,0,lift ? -1 : tri_floor]) tri_body(inner, height*2);
    }
}

module shaft(){
    collar = shaft_radius/2;
    rotate([28,90,0]) translate([0,0,-shaft_length/2] ) rotate([0,0,45]){
      cylinder(h=shaft_length,r=shaft_radius,$fn = shaft_facets);
      translate([0,0,shaft_length/2-collar]) cylinder(h=collar*3,r=shaft_radius+collar,$fn = 8);}
}

module dome(inset=0, trim=0){ //trim: raise the flat bottom, avoids coplanar faces between nested domes
  rotate([28,80,0]) translate([-sphere_radius/8,0,-sphere_radius*1.5])
  difference(){
    resize (inset ? [2,2,1.85]*sphere_radius - [2,2,2]*inset : [0,0,sphere_radius*1.85]) sphere(r = sphere_radius, $fn=res); //trim bottom
    translate([0,0,-sphere_radius*.8 + trim]) cube([sphere_radius*3,sphere_radius*3,sphere_radius*2], center=true);} //wide enough to trim an outset dome too
}

module base(){
  difference(){
    dome();
    minkowski(){ hull() gear(); cylinder(d=ring_radius/8, h=1.5, $fn = res);}
    if (is_undef(plate_snug) || plate_snug) medallion(1.5, 2.75); //pocket matches the plate so they print in place and fuse
    else medallion(2.5, 2.5); //oversized pocket leaves a glue gap
    if (!is_undef(name_txt)) name_text(true);
  }
}

function split_lines(s, i=0, cur="") =
  i == len(s) ? [cur] : s[i] == "\n" ? concat([cur], split_lines(s, i+1)) : split_lines(s, i+1, str(cur, s[i]));

has_plaque = !is_undef(plaque) && plaque;
name_top = has_plaque ? -plaque_raise : 0; //dome inset of the surface the name is flush with

module name_prism() //projects a 2D child onto the front of the dome at the name position
  translate([0,0,height/2+2]) linear_extrude(height = sphere_radius*2) rotate(up_ang-90) translate([0, -name_drop]) children();

module name_box(r){ //the name's text block grown by r, rounded
  lines = split_lines(name_txt);
  offset(r=r, $fn=res) square([0.836*name_size*max([for (l = lines) len(l)]), name_size*(1 + 1.4*(len(lines)-1))], center=true);
}

module name_text(cut){ //name (and optional border) projected onto the front of the dome or plaque, name_depth deep
  lines = split_lines(name_txt);
  border_out = plaque_margin - name_border_inset;
  module cutter() difference(){
    name_prism(){
      for (i = [0:len(lines)-1]) translate([0, ((len(lines)-1)/2 - i)*name_size*1.4 - name_size/2])
        text(text = lines[i], font = name_fnt, size = name_size, halign = "center");
      if (!is_undef(name_border) && name_border) difference(){ name_box(border_out); name_box(border_out - name_border_width); }
    }
    dome(name_top + name_depth);
  }
  if (cut) cutter(); else intersection(){ cutter(); dome(name_top, .01); }
}

module plaque_part(){ //rounded panel around the name, raised plaque_raise off the dome
  difference(){
    intersection(){
      name_prism() name_box(plaque_margin);
      dome(-plaque_raise-.1, .01);
    }
    dome();
    name_text(true);
  }
}

module medallion(h, rad, t, to){
 rotate([28,80,0]) translate([-sphere_radius/8, 0, -sphere_radius*1.3-.01])
    if (!to) difference(){cylinder(h=h, r=sphere_radius-rad, $fn=res);
    if(t) make_text();} //carve out text
    else make_text(); //insert text
}

module make_text(){
   rotate ([0,0,90]) translate([0, len(txt)*txt_size[0]/2 *0.92, -.01])  linear_extrude(height = is_undef(txt_depth) ? 0.5 : txt_depth)
    for (i = [0:len(txt)-1]) translate([0,txt_spc[i], 0])
      if (txt[i] == "@mouse") mouse(txt_size[i]);
      else mirror([1, 0, 0]) text(text = txt[i], font = fnt, size = txt_size[i], halign = "center");
}

module mouse(h){ //mouse-head silhouette, h tall, centered on the origin
  scale(h/2.55) translate([0, -.275]){
    circle(r=1, $fn=res);
    for (x = [-1, 1]) translate([x*.9, .95]) circle(r=.6, $fn=res);
  }
}

module assembly(){
  translate([0,0,height/2]){
    if (part==0 || part==1) color(clr[1]) base();
    if (part==0 || part==2) color(clr[2]) gear();
    if (part==0 || part==3) color(clr[3]) shaft();
    if (part==0 || part==7) color(clr[7]) medallion(1.5, 2.75, true);
    if (part==0 || part==8) color (clr[8]) medallion(1.5, 0, true, true);
    if (part==0 || part==9) color (clr[9]) flare();
    if (!is_undef(ring_txt) && (part==0 || part==10)) color(clr[10]) ring_text();
    if (!is_undef(name_txt) && (part==0 || part==11)) color(clr[11]) name_text();
    if (has_plaque && (part==0 || part==12)) color(clr[12]) plaque_part();
  }
  if (part==0 || part==4) color(clr[4]) triangle(1.03, .88, .75);
  if (part==0 || part==5) color(clr[5]) triangle(.75, .92, .6, tri_floor);
  if (part==0 || part==6) color(clr[6]) triangle(.6, .99, lift=tri_floor);
}

//upright stands the trophy on its bottom plate, facing -y (front view); applies to every part so exports stay aligned
if (!is_undef(upright) && upright)
  rotate([0,0,270 - atan2(cos(80)*sin(28), -sin(80))]) rotate([-28,0,0]) rotate([0,-80,0]) assembly();
else assembly();
