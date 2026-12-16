shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(.32,.37,.41,1.);
uniform float metal = 0.;
uniform float paving = 0.;
varying vec3 at;
void vertex() { at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment() {
	float grain=sin(at.x*57.+sin(at.z*33.))*sin(at.y*49.+at.z*63.);
	float bedding=sin(at.y*13.+sin(at.x*.3)*.35)*.012;
	vec2 cell=fract(at.xz*.55);
	vec2 edge=min(cell,1.-cell);
	float joint=mix(1.,smoothstep(.006,.017,min(edge.x,edge.y)),paving);
	float tile=sin(floor(at.x*.55)*7.+floor(at.z*.55)*13.)*.025;
	ALBEDO=tint.rgb*(.96+grain*.018+bedding+tile*paving)*mix(.72,1.,joint);
	METALLIC=metal*.56;
	ROUGHNESS=mix(.82,.53,metal);
	SPECULAR=mix(.22,.4,metal);
	NORMAL_MAP=vec3(.5+grain*.012,.5+bedding*.4,1.);
	NORMAL_MAP_DEPTH=.14;
}
