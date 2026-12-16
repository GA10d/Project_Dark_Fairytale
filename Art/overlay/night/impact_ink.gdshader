shader_type canvas_item;
render_mode unshaded;
uniform sampler2D figure : filter_linear, repeat_disable;
uniform bool afterimage=false;
float hash(float k){return fract(sin(k*127.13)*43758.5);}
void fragment(){
	vec2 p=UV-.5;
	float aspect=SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
	p.x*=aspect;
	vec2 uv=p/vec2(1.50,1.)+.5;
	vec4 pose=texture(figure,uv);
	float r=length(p*vec2(.90,1.10));
	float angle=atan(p.y,p.x+.00001);
	float sector=floor((angle+3.141593)*30.);
	float spoke=fract((angle+3.141593)*30.);
	float line=step(spoke,.017+.14*r)*smoothstep(.29+hash(sector)*.34,.61+hash(sector)*.23,r);
	float shards=step(.945,hash(sector+4.))*step(spoke,.11)*smoothstep(.31,.38,r)*(1.-smoothstep(.45,.55,r));
	vec3 black=vec3(.034,.017,.046);
	vec3 paper=vec3(.99,.865,.669);
	vec3 red=vec3(.63,.10,.091);
	float value=dot(pose.rgb,vec3(.3,.59,.11))/max(.01,pose.a);
	vec3 body=mix(black,red,smoothstep(.13,.17,value));
	body=mix(body,paper,smoothstep(.49,.54,value));
	vec3 bg=mix(vec3(.90,.67,.44),paper,1.-smoothstep(.19,.85,r));
	if(afterimage){
		bg=black;
		body=mix(vec3(.91,.365,.105),paper,step(.37,value));
		body=mix(body,red,step(.86,value));
	}
	bg=mix(bg,afterimage?red:black,clamp(line+shards,0.,1.));
	vec3 c=mix(bg,body,smoothstep(.13,.81,pose.a));
	if(UV.y<.11 || UV.y>.89)c=vec3(0.);
	COLOR=vec4(c,COLOR.a);
}
