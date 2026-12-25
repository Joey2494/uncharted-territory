shader_type spatial;
// Rough masonry and sand carry their detail in the albedo. Interpolate
// torch lighting over the relief mesh instead of relighting every grain.
render_mode vertex_lighting, diffuse_lambert, specular_disabled;
uniform vec3 clay : source_color = vec3(.602,.482,.347);
uniform vec3 ash : source_color = vec3(.508,.454,.391);
varying vec3 world;
varying float facing;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing=clamp(NORMAL.y,0.,1.);
}

uniform sampler2D lattice : repeat_enable, filter_linear;
float field(vec2 p){
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return texture(lattice,(floor(p)+f+0.5)/256.0).r;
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
