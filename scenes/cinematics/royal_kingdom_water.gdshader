shader_type spatial;
render_mode cull_disabled;

uniform float shot_time = 0.0;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float ripples = sin(world_xz.y * 5.2 - shot_time * 1.46 + sin(world_xz.x * 1.71));
	float streak = pow(max(0.0, ripples * 0.68 + 0.32 * cos(world_xz.x * 4.30)), 8.0);
	float reflection = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.25);
	ALBEDO = mix(vec3(0.040, 0.049, 0.052), vec3(0.13, 0.14, 0.14), reflection);
	EMISSION = vec3(0.38, 0.22, 0.085) * (streak * 0.26 + 0.13 * reflection);
	ROUGHNESS = 0.38;
	SPECULAR = 0.48;
}
