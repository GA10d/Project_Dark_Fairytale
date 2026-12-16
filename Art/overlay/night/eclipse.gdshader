shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int wall=0;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float h(vec2 x){
 vec3 q=fract(x.xyx*vec3(.1079,.1031,.109));
 q+=dot(q,q.yzx+37.73);
 return fract((q.x+q.y)*q.z);
}
float mist(vec2 p){
 vec2 f=fract(p); f=f*f*(3.-2.*f); vec2 k=floor(p);
 return mix(mix(h(k),h(k+vec2(1,0)),f.x),mix(h(k+vec2(0,1)),h(k+1.),f.x),f.y);
}
void fragment(){
 float x=wall==0?-pos.z:(wall==2?pos.z:(wall==1?pos.x:-pos.x));
 vec2 p=vec2(x-(wall%2==0?.12:2.4),pos.y-2.02);
 vec2 q=p-vec2(.373,.017);
 float r=length(q);
 float corona=exp(-r*1.82);
 float marbling=mist(q*4.)*.46+mist(q*11.)*.36+mist(q*22.)*.18;
 float wind=TIME*.024;
 float cloud=mist(p*vec2(.98,6.)+wind)+.53*mist(p*vec2(2.4,13.)+wind*1.32);
 float veil=smoothstep(.79,1.27,cloud);
 vec3 c=mix(vec3(.012,.006,.028),vec3(.194,.016,.032),1.-smoothstep(-.91,1.47,p.y));
 if(wall==0){
  c+=vec3(1.12,.026,.018)*corona;
  float disc=1.-smoothstep(.614,.634,r);
  vec3 moon=mix(vec3(.88,.047,.014),vec3(2.21,.279,.102),marbling+.36*q.y);
  moon+=vec3(.46,.151,.067)*smoothstep(.541,.625,r);
  c=mix(c,moon,disc);
  c+=vec3(.44,.036,.019)*(1.-smoothstep(.0,.063,abs(r-.634)));
 }else{c+=vec3(.137,.018,.014)*exp(-abs(p.y));}
 c=mix(c,vec3(.068,.005,.018),veil*.51);
 ALBEDO=c;
}
