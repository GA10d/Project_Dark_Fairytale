shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float offset=0.;
varying float u;
void vertex(){
 u=clamp(VERTEX.y,0.,1.);
 float k=TIME*4.+offset;
 VERTEX.y*=.81+.16*sin(k)+.09*cos(k*2.152);
 VERTEX.x+=u*u*(.17*sin(k)+.09*sin(k*2.1));
 VERTEX.z+=u*.14*sin(.78*k+u*5.);
}
void fragment(){
 float heat=clamp(.86-u+.08*sin(offset+TIME*6.)+.12*NORMAL.x,0.,1.);
 ALBEDO=mix(vec3(.99,.055,.004),vec3(1.68,.32,.006),smoothstep(.08,.47,heat));
 ALBEDO+=vec3(1.4,1.05,.164)*smoothstep(.47,.72,heat);
}
