shader_type canvas_item;
// Backdrop of the wardrobe. Slow parallax sparkles, no screen copy.
uniform float dawn = 0.;
float hash(vec2 q){return fract(sin(dot(q,vec2(27.23,78.61)))*45758.53);}
void fragment(){
 vec2 p=UV-.5;
 float top=exp(-length(vec2(p.x*.95,p.y+.26))*3.7);
 float amber=exp(-length(vec2((p.x+.42)*1.3,p.y-.16))*3.6);
 vec3 c=mix(vec3(.019,.026,.05),vec3(.11,.184,.263),top);
 c+=vec3(.117,.055,.017)*amber;
 c+=dawn*vec3(.205,.103,.054)*top;
 float r=length(p*vec2(1.778,1.));
 c+=vec3(.64,.51,.35)*.12*(1.-smoothstep(.0,.0017,abs(r-.56)));
 float a=atan(p.y,p.x*1.778);
 c+=vec3(.64,.51,.35)*.2*(1.-smoothstep(.0,.015,abs(r-.562)))*step(.983,cos(118.*a));
 vec2 star=UV*vec2(27.,17.)+vec2(.004,.038)*TIME;
 float k=hash(floor(star));
 vec2 f=fract(star)-.15-.7*vec2(hash(floor(star)+24.),hash(floor(star)+12.));
 float particle=(1.-smoothstep(.0,.033,length(f)))*step(.67,k)*(.5+.48*sin(TIME*k*1.2+k*112.));
 c+=particle*vec3(.98,.77,.44);
 COLOR=vec4(c,COLOR.a);
}
