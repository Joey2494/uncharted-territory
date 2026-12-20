shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;
uniform float clock;
uniform float layer;
uniform float charge;
varying vec3 stone;
void vertex(){
	vec3 n=normalize(VERTEX);
	// Split mineral planes with an off-centre crest and a broken lower edge.
	float r=1./max(.72,max(abs(n.x)*.92+abs(n.y)*.62,abs(n.z)+abs(n.y)*.51));
	stone=n*r;
	stone.x+=.18*stone.y+.09*stone.z;
	stone.y=min(stone.y,1.02+.36*stone.x-.17*stone.z);
	stone.y=max(stone.y,-.94+.24*stone.z);
	VERTEX=stone*vec3(.38,.63,.34)*(1.-layer*.21);
}
void fragment(){
	vec3 p=stone*1.65;
	float grain=.55*sin(p.x*4.7+sin(p.z*3.7))*sin(p.y*3.9+sin(p.x*2.8));
	grain+=.30*sin(p.x*11.3+p.y*9.7)*sin(p.z*10.1-p.x*8.4);
	grain+=.15*sin(p.x*27.1+p.z*23.4)*sin(p.y*25.8-p.z*21.3);
	float seam=p.x+p.y*.9+p.z*.8+.19*grain;
	float vein=abs(sin(seam*2.+.25*sin(p.y*4.)));
	float branch=abs(sin(p.y*4.-p.z*2.+grain));
	float flow=.5+.5*cos(4.*p.y-2.*clock+seam);
	float fissure=1.-smoothstep(.065,.19+.09*charge,min(vein,branch*2.+vein*.13));
	vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float lit=.5+.5*dot(face,normalize(vec3(-.6,.8,.45)));
	vec3 bronze=mix(vec3(.22,.14,.085),vec3(.79,.60,.31),clamp(lit*.83+.16*grain,0.,1.));
	vec3 ivory=vec3(1.,.91,.69);
	float heart=exp(-2.6*dot(stone.xy,stone.xy));
	float glow=clamp(fissure*(.88+.26*flow+.35*charge)+heart*.55,0.,1.);
	float edge=pow(1.-abs(dot(face,normalize(VIEW))),2.);
	vec3 border=mix(vec3(.19,.32,.46),vec3(.44,.68,.85),charge);
	ALBEDO=mix(mix(bronze,border,.69*edge),ivory,glow);
	EMISSION=ivory*glow*(.22+.38*charge);
	ALPHA=layer<.5 ? .96 : (.085+.43*fissure);
}