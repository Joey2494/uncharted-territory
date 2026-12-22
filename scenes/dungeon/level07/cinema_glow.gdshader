shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, cull_disabled;
uniform vec3 tint : source_color;
uniform float strength = 0.0;
uniform float core = 0.0;
void vertex(){
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz*size,0.), vec4(INV_VIEW_MATRIX[1].xyz*size,0.),vec4(INV_VIEW_MATRIX[2].xyz*size,0.),MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	float veil=exp(-5.8*r*r)*(1.-smoothstep(.74,1.,r));
	float star=exp(-24.*r)+.16*exp(-abs(p.y)*108.-abs(p.x)*5.);
	ALBEDO=tint;
	ALPHA=strength*(veil*.56+core*star);
}
