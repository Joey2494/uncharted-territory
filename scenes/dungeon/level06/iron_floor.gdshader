shader_type spatial;
varying vec3 at;
void vertex() { at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 tile=fract(at.xz*.5);
	vec2 edge=min(tile,1.0-tile);
	float joint=smoothstep(.006,.020,min(edge.x,edge.y));
	float variation=sin(at.x*.44+sin(at.z*.72))*.5+.5;
	float scoring=pow(abs(sin(at.x*41.0+at.z*29.0)),14.0);
	vec2 bolt=min(abs(tile-vec2(.055)),abs(tile-vec2(.945)));
	float rivet=1.0-smoothstep(.010,.020,length(bolt));
	vec3 stone=mix(vec3(.19,.195,.18),vec3(.27,.275,.255),variation);
	ALBEDO=mix(stone*.72,stone,joint)*(1.0-scoring*.012)+rivet*vec3(.05,.05,.045);
	METALLIC=.035+rivet*.35;
	SPECULAR=.23;
	ROUGHNESS=.72+variation*.10;
	NORMAL_MAP=vec3(.5+sin(at.x*61.0)*.012,.5+sin(at.z*53.0)*.012,1.0);
	NORMAL_MAP_DEPTH=.12;
}
