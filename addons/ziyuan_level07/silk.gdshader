shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 ink : source_color;
uniform vec4 rim : source_color;
uniform float sheen = 0.78;
uniform float flutter = 0.0;
uniform float pulse = 0.0;
varying vec3 model_point;

void vertex(){
	model_point = VERTEX;
	float sway = sin(TIME * 2.1 + VERTEX.y * 2.2 + VERTEX.x * 1.7);
	VERTEX.x += flutter * UV.y * UV.y * sway;
	VERTEX.z += flutter * UV.y * UV.y * cos(TIME * 1.6 + VERTEX.x * 2.7);
}
void fragment(){
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.35);
	float silk = 0.5 + 0.5 * cos(39.0 * UV.x + model_point.y * 2.0);
	float wash = 0.08 + 0.16 * max(0., NORMAL.y) + 0.09 * silk;
	float glow = (wash + edge * 1.18 + UV.y * UV.y * 0.28) * sheen;
	ALBEDO = mix(ink.rgb, rim.rgb, min(1.0, glow + pulse * 0.35));
}
