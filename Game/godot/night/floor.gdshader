shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float width = 8.0;
uniform int night = 0;
uniform float show_grid = 1.0;   // 安全屋不画格子
// 新房子（3 厨房、4 阁楼、5 地下室、6 主卧、7 后院、8 花园、9 树屋、10 屋顶、11 客厅）的门缝光：门的位置、往房间里斜的程度、强度
uniform float leak_x = 1.64;
uniform float leak_slant = .34;
uniform float leak_amount = 1.;
uniform float moon = 1.;         // 西窗投在地上的红光（室外没有窗框）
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

float fbm(vec2 a){return .5*noise2(a)+.25*noise2(a*2.03+7.1)+.125*noise2(a*4.01+3.3)+.0625*noise2(a*8.07+1.7);}
// 新房子的地面。返回反照率，rough/spec 写回
vec3 house(int k,float aa,out float rough,out float spec){
 float n=fbm(wp*1.3), fine=noise2(wp*23.);
 if(k==3){ // 厨房：黑白格油毡，磨旧、有油渍
  vec2 q=wp*2.;
  float chk=mod(floor(q.x)+floor(q.y),2.);
  vec2 e=(.5-abs(fract(q)-.5))/2.;
  float seam=stroke(min(e.x,e.y),.0015,aa);
  vec3 c=mix(vec3(.03,.029,.03),vec3(.22,.2,.165),chk);
  c*=.82+.3*n; c=mix(c,c*vec3(.75,.6,.42),smoothstep(.55,.8,fbm(wp*.6+9.)));
  rough=.32+.3*fine; spec=.45;
  return c*(1.-seam*.5);
 }
 if(k==4){ // 阁楼：宽木板，积灰，钉子
  vec2 q=wp*vec2(2.6,.32); q.y+=rnd(vec2(floor(q.x),3.));
  vec2 e=(.5-abs(fract(q)-.5))/vec2(2.6,.32);
  float seam=stroke(min(e.x,e.y),.002,aa);
  float b=rnd(floor(q));
  float grain=noise2(wp*vec2(40.,1.4)+.3*noise2(wp*3.));
  vec3 c=vec3(.27,.2,.145)*(.7+.4*b+.2*grain);
  float dust=smoothstep(.45,.75,fbm(wp*.8+2.));
  c=mix(c,vec3(.38,.35,.31),dust*.5);
  vec2 nl=abs(fract(q*vec2(1.,3.))-vec2(.5,.08));
  float nail=1.-smoothstep(.0,.03,length(nl/vec2(2.6,.96)));
  rough=.78+.18*dust; spec=.2;
  return c*(1.-seam*.6)+vec3(.08)*nail;
 }
 if(k==5){ // 地下室：水泥板，裂缝，水渍，霜
  vec2 q=wp*.5;
  vec2 e=(.5-abs(fract(q)-.5))*2.;
  float seam=stroke(min(e.x,e.y),.004,aa);
  float crack=stroke(noise2(wp*1.7)-.5,.006,aa*2.)*step(.55,noise2(wp*.4+5.));
  vec3 c=vec3(.21,.215,.22)*(.7+.45*n+.08*fine);
  float wet=smoothstep(.55,.72,fbm(wp*.45+1.));
  c=mix(c,vec3(.05,.065,.075),wet*.7);
  float frost=smoothstep(.62,.8,fbm(wp*.9+13.));
  c=mix(c,vec3(.42,.5,.56),frost*.5);
  rough=mix(.85,.25,max(wet,frost*.6)); spec=.3+wet*.3;
  return c*(1.-seam*.55)*(1.-crack*.6);
 }
 if(k==6){ // 主卧：深紫地毯，菱形暗纹，边上一圈金线
  float d=max(abs(wp.x),abs(wp.y));
  vec2 r=vec2(wp.x+wp.y,wp.x-wp.y)*.7071*1.5;
  vec2 g=abs(fract(r)-.5);
  float lattice=stroke(min(g.x,g.y),.03,aa*1.5);
  float rose=1.-smoothstep(.1,.13,length(fract(r)-.5));
  vec3 c=vec3(.2,.085,.17)*(.85+.25*fine+.15*n);
  c=mix(c,vec3(.3,.13,.22),lattice*.6+rose*.5);
  float bord=stroke(d-(width*.5-.35),.05,aa)+stroke(d-(width*.5-.18),.02,aa);
  c=mix(c,vec3(.5,.34,.15),clamp(bord,0.,1.));
  rough=.95; spec=.1;
  return c;
 }
 if(k==7||k==8){ // 后院：草皮和泥地；花园：翻过的土垄和砖砌小路
  float blade=noise2(wp*vec2(60.,8.))*noise2(wp*vec2(9.,55.));
  vec3 grass=mix(vec3(.05,.085,.04),vec3(.11,.17,.07),n)*(.75+.6*blade);
  vec3 dirt=vec3(.1,.075,.055)*(.8+.4*fine);
  float bare=smoothstep(.5,.66,fbm(wp*.5+4.));
  vec3 c=mix(grass,dirt,bare);
  if(k==8){
   float row=.5+.5*sin(wp.y*6.28*1.6);
   c=mix(dirt*(.7+.5*row),grass,smoothstep(.55,.75,n)*.6);
   vec2 bq=wp*vec2(4.,8.); bq.x+=.5*mod(floor(bq.y),2.);
   vec2 be=(.5-abs(fract(bq)-.5))/vec2(4.,8.);
   float path=smoothstep(width*.5+.02,width*.5+.06,max(abs(wp.x),abs(wp.y)));
   vec3 brick=vec3(.2,.08,.06)*(.75+.45*rnd(floor(bq)))*(1.-.6*stroke(min(be.x,be.y),.003,aa));
   c=mix(c,brick,path);
  }
  rough=.95; spec=.1;
  return c;
 }
 if(k==10){ // 屋顶：深色石板瓦，一排排错缝，瓦缝和下沿积着雪，几片被风吹成的雪斑
  vec2 q=wp*vec2(3.,4.); q.x+=.5*mod(floor(q.y),2.);
  vec2 f=fract(q), id=floor(q);
  float b=rnd(id);
  float lip=1.-smoothstep(.0,.07,f.y);                     // 上一排压下来的边：一道暗缝
  float side=1.-smoothstep(.0,.035,min(f.x,1.-f.x));
  float chip=step(.86,rnd(id+3.))*(1.-smoothstep(.0,.18,length(f-vec2(rnd(id+5.),.85))));  // 缺角
  vec3 c=mix(vec3(.125,.137,.17),vec3(.17,.18,.215),b)*(.82+.25*noise2(wp*vec2(30.,6.))+.12*n);
  c*=1.-.28*smoothstep(.55,1.,f.y);                      // 每片瓦靠上一点被上一排挡着，暗一点
  c=mix(c,c*.35,max(lip*.85,side*.6));
  c=mix(c,vec3(.09,.095,.11),chip*.7);
  float wind=fbm(wp*vec2(.9,1.6)+vec2(4.,1.));
  float groove=(1.-smoothstep(.04,.1+.14*wind,f.y))*smoothstep(.35,.65,noise2(wp*2.3+b*3.))*.85;
  float drift=smoothstep(.66,.72,wind+.06*noise2(wp*7.))*(.55+.25*noise2(wp*9.));
  float edge=smoothstep(width*.5-.05,width*.5+.5,max(abs(wp.x),abs(wp.y)));
  float snow=clamp(max(max(groove,drift),edge*smoothstep(.3,.5,wind+.2*noise2(wp*5.)))+side*.2*wind,0.,1.);
  vec3 sc=vec3(.74,.79,.87)*(.92+.1*fine);
  c=mix(c,sc,snow);
  rough=mix(.5+.2*b,.92,snow); spec=mix(.38,.2,snow);
  return c;
 }
 if(k==11){ // 客厅：人字纹拼花木地板，中间铺一张旧波斯地毯（深蓝底、锈红边、中间一个菱形大花），两头有流苏
  vec2 q=wp*2.; vec2 id=floor(q); vec2 f=fract(q);
  float alt=mod(id.x+id.y,2.);
  float u=alt>.5?f.y:f.x;
  float pf=fract(u*3.), pl=floor(u*3.);
  float pseam=1.-smoothstep(.0,.05,min(pf,1.-pf));
  float cseam=1.-smoothstep(.0,.02,min(min(f.x,1.-f.x),min(f.y,1.-f.y)));
  float b=rnd(id*3.+pl);
  float grain=noise2(alt>.5?wp*vec2(3.,46.):wp*vec2(46.,3.));
  vec3 c=vec3(.2,.12,.07)*(.68+.36*b+.18*grain);
  c*=1.-.55*max(pseam*.7,cseam);
  rough=.42+.2*grain; spec=.38;
  vec2 rs=vec2(width*.5-.72,width*.5-1.02);
  vec2 r=abs(wp)-rs;
  float d=-max(r.x,r.y);                                  // 地毯里离边多远
  float rug=smoothstep(-.012,.012,d);
  vec2 lz=vec2(wp.x+wp.y,wp.x-wp.y)*.7071*3.2;
  vec2 lg=abs(fract(lz)-.5);
  float lattice=stroke(min(lg.x,lg.y),.035,aa*3.);
  float dot_=1.-smoothstep(.06,.1,length(fract(lz)-.5));
  vec3 rc=vec3(.045,.06,.12)*(.85+.25*fine+.2*n);
  rc=mix(rc,vec3(.08,.1,.19),lattice*.7);
  rc=mix(rc,vec3(.25,.12,.08),dot_*.5);
  float md=abs(wp.x)*.75+abs(wp.y);                       // 中间的大菱形花
  float med=1.-smoothstep(1.15,1.2,md);
  rc=mix(rc,mix(vec3(.2,.07,.06),vec3(.06,.08,.15),.5+.5*sin(md*18.)),med*.85);
  rc=mix(rc,vec3(.42,.3,.14),stroke(md-1.18,.02,aa)+stroke(md-.35,.03,aa));
  float band=smoothstep(.12,.14,d)*(1.-smoothstep(.46,.48,d));
  vec2 bm=abs(fract(wp*2.5)-.5);
  vec3 bc=vec3(.24,.075,.05)*(.85+.3*fine);
  bc=mix(bc,vec3(.38,.27,.12),stroke(min(bm.x,bm.y)-.2,.04,aa*3.));
  rc=mix(rc,bc,band);
  rc=mix(rc,vec3(.38,.27,.12),clamp(stroke(d-.1,.012,aa)+stroke(d-.5,.012,aa),0.,1.));
  float wear=smoothstep(.55,.78,fbm(wp*.7+6.));          // 磨薄的地方发灰
  rc=mix(rc,vec3(.13,.13,.15),wear*.45);
  float fr=(1.-smoothstep(.0,.01,abs(wp.y)-rs.y-.13))*step(rs.y,abs(wp.y))*step(abs(wp.x),rs.x-.02);
  float fstr=stroke(fract(wp.x*22.)-.5,.18,aa*20.);
  vec3 fc=vec3(.36,.33,.27)*(.7+.3*fine);
  c=mix(c,rc,rug);
  c=mix(c,fc,fr*fstr);
  rough=mix(rough,.96,max(rug,fr*fstr)); spec=mix(spec,.08,rug);
  return c;
 }
 // 9 树屋：短而不齐的粗木板，板缝里是黑的
 vec2 q=wp*vec2(3.3,.55); q.y+=rnd(vec2(floor(q.x),7.))*1.7;
 vec2 e=(.5-abs(fract(q)-.5))/vec2(3.3,.55);
 float gap=1.-smoothstep(.006,.022,min(e.x,e.y));
 float b=rnd(floor(q));
 float grain=noise2(wp*vec2(30.,2.)+.5*noise2(wp*4.));
 vec3 c=mix(vec3(.2,.13,.08),vec3(.14,.1,.075),b)*(.7+.3*grain+.1*n);
 rough=.85; spec=.18;
 return c*(1.-gap*.85);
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
 if(night>=3){
  float r,sp;
  ALBEDO=house(night,aa,r,sp)*(.5+.5*inside)*.8;
  ROUGHNESS=r; SPECULAR=sp;
 }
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
 e+=moon*reflected*cut*frame*(1.-sh*.46)*(.46+grain*.11);
 e+=reflected*.14*exp(-.32*dot(uv-vec2(0.,1.3),uv-vec2(0.,1.3)));
 if(night!=2){
  float path=p.y+1.18;
  float lateral=wp.x-leak_x+leak_slant*path;
  float leak=(1.-smoothstep(.145,.21,abs(lateral)))*(1.-smoothstep(2.83,3.12,path));
  e+=leak_amount*vec3(.43,.14,.034)*(leak*.72+.28*exp(-lateral*lateral*3.))*exp(-path*.38);
 }
 EMISSION=e;
}
