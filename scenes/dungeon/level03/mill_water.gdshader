shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec2 flow = vec2(1.0,0.0);
uniform vec2 half_size;
uniform bool spill = false;
uniform bool deep = false;
varying vec3 pos;

void vertex(){
	pos = VERTEX;
}
float ripple(vec2 p,float t){
	return sin(p.x*4.6+t+sin(p.y*4.0+t*0.6)*0.66)*0.40
		+sin(dot(p,vec2(8.3,5.6))+t*1.21)*0.21
		+sin(dot(p,vec2(11.4,-7.7))+t*1.87)*0.11
		+sin(p.y*14.0+sin(p.x*5.2+t)*1.7+t*0.53)*0.10;
}
void fragment(){
	vec2 uv=spill ? pos.xy : pos.xz;
	if(deep) uv+=vec2(sin(uv.y*0.6),cos(uv.x*0.41))*0.78;
	vec2 p=vec2(dot(uv,flow),dot(uv,vec2(-flow.y,flow.x)));
	float t=mod(TIME,1600.0)*(spill ? 5.0 : 1.24);
	float h=ripple(p,t);
	float dx=ripple(p+vec2(0.025,0.0),t)-h;
	float dy=ripple(p+vec2(0.0,0.025),t)-h;
	vec2 slope=flow*dx+vec2(-flow.y,flow.x)*dy;
	vec3 offset=spill ? vec3(slope,0.0) : vec3(slope.x,0.0,slope.y);
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(offset,0.0)).xyz*1.4);
	vec2 edge=half_size-abs(uv);
	float bank=min(edge.x,edge.y);
	float foam=(1.0-smoothstep(0.015,0.13+0.07*h,bank))*(0.54+0.35*h);
	float glint=pow(max(0.0,1.0-abs(h+0.21*sin(p.y*3.7))*1.65),8.0);
	float reflected=pow(max(0.0,dot(reflect(-VIEW,NORMAL),normalize(vec3(-0.26,0.68,0.68)))),14.0);
	vec3 blue=mix(vec3(0.036,0.157,0.218),vec3(0.105,0.405,0.46),0.48+0.27*h);
	if(spill){
		blue+=vec3(0.04,0.10,0.12)*sin(p.y*51.0+h*2.0);
		foam+=0.42*(1.0-smoothstep(0.0,0.24,uv.y+half_size.y));
	}
	if(deep){blue*=0.37; reflected*=0.17; glint*=0.26;}
	ALBEDO=blue+vec3(0.34,0.54,0.54)*foam;
	EMISSION=blue*0.11+vec3(0.35,0.66,0.76)*(reflected*0.23+glint*0.062);
	ROUGHNESS=0.22+0.06*h;
	SPECULAR=0.46;
}
