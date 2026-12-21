shader_type spatial;
uniform vec4 dye : source_color;
uniform vec2 extent;
uniform bool throne;
varying vec2 cloth;
void vertex(){
	cloth=VERTEX.xz;
}
float seam(float x, float w){
	return 1.0-smoothstep(w,w+0.019,abs(x));
}
void fragment(){
	vec2 p=abs(cloth);
	vec2 e=extent-p;
	float margin=min(e.x,e.y);
	float fold=sin(2.4*cloth.x+sin(cloth.y*0.88))*0.04+sin(cloth.y*5.3+cloth.x)*0.021;
	float fibre=fract(sin(dot(floor(cloth*42.0),vec2(41.7,92.1)))*12342.1);
	vec3 velvet=dye.rgb*(0.84+fold+0.15*fibre);
	float border=seam(margin-0.24,0.017)+seam(margin-0.42,0.012);
	float lozenge=abs(fract((cloth.y+0.12)*2.0)-0.5)*0.39+abs(e.x-0.33);
	border=max(border,seam(lozenge-0.084,0.012)*step(0.45,e.y));
	vec2 q=cloth-vec2(0,sign(cloth.y)*max(0.0,extent.y-1.22));
	float seal=seam(length(q)-0.53,0.019)+seam(abs(q.x)+abs(q.y)-0.43,0.016);
	if(throne){
		float radius=length(cloth);
		float a=atan(cloth.y,cloth.x+0.00001);
		float spike=0.77+0.68*pow(abs(cos(a*6.0)),10.0);
		float rays=(1.0-smoothstep(spike,spike+0.022,radius))*smoothstep(0.63,0.69,radius);
		velvet*=mix(0.36,1.0,smoothstep(0.51,0.63,radius));
		seal=max(seal,0.55*rays+seam(radius-0.61,0.02)+seam(radius-1.54,0.012));
	}
	ALBEDO=mix(velvet,vec3(0.49,0.367,0.215),clamp(max(border,seal),0.0,1.0)*(0.62+fibre*0.16));
	ROUGHNESS=0.98;
	SPECULAR=0.08;
}
