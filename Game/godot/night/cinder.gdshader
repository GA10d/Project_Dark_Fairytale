shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float offset=0.;
// 火的三段颜色（默认是普通火焰；灶火换成蓝白）
uniform vec3 tip=vec3(.99,.055,.004);
uniform vec3 body=vec3(1.68,.32,.006);
uniform vec3 core=vec3(1.4,1.05,.164);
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
 ALBEDO=mix(tip,body,smoothstep(.08,.47,heat));
 ALBEDO+=core*smoothstep(.47,.72,heat);
}
