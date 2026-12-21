shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;
void vertex(){
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz*size,0.),vec4(INV_VIEW_MATRIX[1].xyz*size,0.),vec4(INV_VIEW_MATRIX[2].xyz*size,0.),MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p = (UV-.5)*2.;
	ALBEDO = vec3(1.,.81,.49);
	ALPHA = .39*pow(max(0.,1.-length(p)),2.);
}
