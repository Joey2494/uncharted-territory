shader_type spatial;
render_mode unshaded, depth_draw_never;
varying vec2 plan;
void vertex() { plan = VERTEX.xz; }
void fragment() {
	float r = length(plan);
	float a = atan(plan.y,plan.x+0.0001);
	float tier = fract(r/6.7);
	float bay = abs(fract(a*7.639437)-0.5);
	float pier = smoothstep(0.41,0.48,bay);
	float ledge = smoothstep(0.90,0.95,tier);
	float slit = (1.0-smoothstep(0.03,0.07,bay))*smoothstep(0.40,0.48,tier)*(1.0-smoothstep(0.76,0.81,tier));
	ALBEDO = vec3(0.045,0.079,0.129)+vec3(0.037,0.056,0.073)*(ledge+0.48*pier);
	ALBEDO += vec3(0.085,0.126,0.163)*slit;
	ALPHA = 0.82*(1.0-smoothstep(16.0,33.0,r));
}
