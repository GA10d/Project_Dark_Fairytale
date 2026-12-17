shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(.3,.7,1.,1.);
uniform int mode=0;
uniform float strength=1.;
uniform float pulse=0.;
uniform bool selected=false;
void fragment(){
 vec2 q=abs(UV-.5)*2.;
 float r=max(q.x,q.y);
 float aa=max(.003,fwidth(r));
 float edge=1.-smoothstep(selected?.015:.006, (selected?.015:.006)+aa,abs(r-.971));
 float tips=smoothstep(.65,.91,min(q.x,q.y));
 float shimmer=1.+pulse*.13*sin(TIME*3.);
 float a=0.;
 if(mode==0){a=.2+.75*edge+.16*tips;}   // 底色 .107 → .2：棋盘提亮以后移动范围也要看得见
 else if(mode==1){a=edge+.15*tips;}
 else if(mode==2){
  float u=fract((UV.x+UV.y)*7.-TIME*.22);
  a=edge+.15*smoothstep(.56,.62,u)+.072;
 }else{
  a=edge*step(.32,fract((UV.x+UV.y)*5.+TIME*.41));
 }
 ALBEDO=(selected?vec3(1.6,.75,.146):col.rgb)*(.88+.26*tips);
 ALPHA=clamp(a*strength*shimmer,0.,1.);
}
