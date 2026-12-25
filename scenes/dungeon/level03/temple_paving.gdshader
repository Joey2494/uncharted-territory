shader_type spatial;
uniform vec3 clay : source_color = vec3(.602,.482,.347);
uniform vec3 ash : source_color = vec3(.508,.454,.391);
varying vec3 world;
varying float facing;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing=clamp(NORMAL.y,0.,1.);
}

float pits(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float field(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(pits(i),pits(i+vec2(1,0)),f.x),
		mix(pits(i+vec2(0,1)),pits(i+1.),f.x),f.y);
}
void fragment(){
	// Hue follows the baked block tint, never a projected tile grid.
	vec2 p=world.xz;
	float tone=smoothstep(.85,1.05,COLOR.r);
	float mottling=field(p*2.3);
	float grain=field(p*31.);
	float vein=field(p*vec2(2.,13.)+mottling*1.8);
	float crown=smoothstep(.67,.99,facing);
	float polish=field(p*.64);
	float cavities=smoothstep(.77,.98,grain);
	float wear=.93+.105*(mottling-.5)+.075*(vein-.5)+.072*(grain-.5)-.105*cavities;
	vec3 stone=mix(ash,clay,tone);
	float edge=mix(.74,1.,crown);
	ALBEDO=stone*wear*edge*(.96+.12*polish);
	// Bounce light inside the worn bevels separates joints from the dark conduits.
	EMISSION=stone*(1.-crown)*.17;
	ROUGHNESS=mix(.97,.81,crown*polish);
	SPECULAR=.16;
}
