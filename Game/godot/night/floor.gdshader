shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float width = 8.0;
uniform int night = 0;
uniform float show_grid = 1.0;   // 安全屋不画格子
varying vec2 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
float rnd(vec2 a){
 vec3 p=fract(a.xyx*vec3(.1031,.11369,.13787));
 p+=dot(p,p.yzx+19.19);
 return fract((p.x+p.y)*p.z);
}
float noise2(vec2 a){
 vec2 u=fract(a);u=u*u*(3.-2.*u);
 vec2 f=floor(a);
 return mix(mix(rnd(f),rnd(f+vec2(1,0)),u.x),mix(rnd(f+vec2(0,1)),rnd(f+vec2(1)),u.x),u.y);
}
float stroke(float d,float w,float blur){return 1.-smoothstep(w,w+blur,abs(d));}
float branch(vec2 p,vec2 a,vec2 b,float r){
 vec2 v=b-a;
 float t=clamp(dot(p-a,v)/dot(v,v),0.,1.);
 return stroke(length(p-a-v*t),r*(1.-.72*t),.045);
}
float tree(vec2 p){
 float m=0.;
 for(int i=0;i<4;i++){
  float x=-1.4+.76*float(i);
  vec2 a=vec2(x,0.), b=vec2(x+.11,.95), c=vec2(x-.32,1.95), d=vec2(x-.22,2.61);
  m=max(m,branch(p,a,b,.081));
  m=max(m,branch(p,b,c,.061));
  m=max(m,branch(p,c,d,.046));
  m=max(m,branch(p,d,d+vec2(-.34,.71),.03));
  m=max(m,branch(p,c,c+vec2(.32,.65),.031));
  m=max(m,branch(p,c+vec2(.19,.37),c+vec2(.53,.44),.022));
 }
 return m;
}
void fragment(){
 float h=width*.5;
 vec2 p=wp+h;
 float sd=max(abs(wp.x),abs(wp.y))-h;
 float inside=1.-smoothstep(-.016,.016,sd);
 float aa=clamp(length(fwidth(p))*.58,.003,.03);
 vec2 g=abs(fract(p+.5)-.5);
 float grid=stroke(min(g.x,g.y),.002,aa);
 float grain=noise2(wp*vec2(49.,1.7)+.28*noise2(wp*4.));
 vec2 q=wp*vec2(5.,.61);
 q.y+=rnd(vec2(floor(q.x),1.));
 if(night==1){q=wp*2.;}
 vec2 seams=(.5-abs(fract(q)-.5))/(night==1?vec2(2.):vec2(5.,.61));
 float joint=stroke(min(seams.x,seams.y),.0015,aa*.7);
 float board=rnd(floor(q));
 float l=0.78+.35*board+.10*grain;
 vec3 wood=vec3(.13,.135,.163)*l;
 if(night==1){
  wood=mix(vec3(.045,.092,.094),vec3(.142,.245,.235),mod(floor(q.x)+floor(q.y),2.))*l;
 }else if(night==2){
  wood=vec3(.146,.104,.171)*l;
  float r=length(wp);
  float dial=stroke(r-3.53,.015,aa)+stroke(r-3.66,.009,aa)+stroke(r-1.35,.016,aa);
  float deg=atan(wp.y,wp.x+.0001);
  dial+=stroke(sin(deg*32.),.055,aa*16.)*stroke(r-3.59,.102,aa);
  dial+=stroke(sin(deg*4.),.014,aa)*stroke(r-2.48,.99,aa);
  wood=mix(wood,vec3(.46,.255,.113),clamp(dial,0.,1.));
 }
ALBEDO=wood*(1.-joint*.46)*(.5+.5*inside)*.35;
 ROUGHNESS=night==1?.32+grain*.24:.69+board*.19;
 SPECULAR=night==1?.37:.27;
vec3 ink=vec3(.036,.091,.142);
 vec3 e=ink*(grid*inside*.42+stroke(sd,.011,aa)*.86)*show_grid;
 // West sash. Coordinates in the window plane; projected to the floor along the moon direction.
 vec2 uv=vec2(wp.y+.12-(p.x+1.1)*.31,(p.x+1.1)*.94-.5);
 vec2 sash=abs(fract(uv/vec2(.823,.98)+.5)-.5);
 float cut=(1.-smoothstep(1.54,1.67,abs(uv.x)))*(1.-smoothstep(1.42,1.5,abs(uv.y-1.46)));
 float frame=smoothstep(.021,.124,min(sash.x,sash.y));
 float sh=0.;
 if(cut>.0){sh=tree(uv);}
 vec3 reflected=vec3(.267,.013,.022)*(1.-smoothstep(-.33,1.56,p.x));
 e+=reflected*cut*frame*(1.-sh*.46)*(.46+grain*.11);
 e+=reflected*.14*exp(-.32*dot(uv-vec2(0.,1.3),uv-vec2(0.,1.3)));
 if(night!=2){
  float path=p.y+1.18;
  float lateral=wp.x-1.64+.34*path;
  float leak=(1.-smoothstep(.145,.21,abs(lateral)))*(1.-smoothstep(2.83,3.12,path));
  e+=vec3(.43,.14,.034)*(leak*.72+.28*exp(-lateral*lateral*3.))*exp(-path*.38);
 }
 EMISSION=e;
}
