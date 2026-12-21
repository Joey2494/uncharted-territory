shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform float accord : hint_range(0.0,1.0) = 0.0;
uniform float phase = 0.0;
uniform float reveal : hint_range(0.0,1.0) = 0.0;
varying vec3 surface_point;
void vertex(){ surface_point=VERTEX; }
void fragment(){
	vec3 p=normalize(surface_point)*4.8;
	p+=.23*sin(p.yzx*1.4+phase*.17)+.11*cos(p.zxy*2.1-phase*.24);
	float grain=.55*sin(p.x*4.7+sin(p.z*3.7))*sin(p.y*3.9+sin(p.x*2.8));
	grain+=.30*sin(p.x*11.3+p.y*9.7)*sin(p.z*10.1-p.x*8.4);
	grain+=.15*sin(p.x*27.1+p.z*23.4)*sin(p.y*25.8-p.z*21.3);
	float seam=abs(sin(p.x+p.y*.9+p.z*.8+.44*grain));
	float old_scar=1.-smoothstep(.04,.22,seam);
	float rim=pow(1.-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),2.3);
	float breath=1.0+.045*sin(phase*1.1);
	vec3 gold=mix(vec3(.50,.212,.048),vec3(1.,.78,.38),.51+.42*grain);
	vec3 night=vec3(.12,.24,.36);
	float dusk=smoothstep(-.14,.86,NORMAL.x-.42*NORMAL.y+.12*grain)*(.73+.12*accord);
	vec3 body=mix(gold,night,dusk)*(1.0-.11*old_scar);
	vec3 limb=mix(vec3(1.,.72,.31),vec3(.34,.66,.98),dusk);
	ALBEDO=body*(.94+.18*accord)*breath;
	ALBEDO+=limb*(rim*.82+old_scar*.22*accord);
	ROUGHNESS=.82;
	METALLIC=.05;
	ALPHA=reveal;
}
