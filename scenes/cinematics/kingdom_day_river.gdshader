shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float shot_time = 0.0;
varying vec2 river_position;

void vertex() {
	river_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float long_ripple = sin(river_position.y * 4.7 - shot_time * 1.54 + sin(river_position.x * 1.65));
	float cross_ripple = cos(river_position.x * 4.4 + river_position.y * 0.74 + shot_time * 0.91);
	float sparkle = pow(max(0.0, long_ripple * 0.61 + cross_ripple * 0.39), 9.0);
	float reflection = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.4);
	vec3 water = mix(vec3(0.035, 0.24, 0.29), vec3(0.23, 0.56, 0.69), reflection * 0.72);
	ALBEDO = water + vec3(0.36, 0.41, 0.32) * sparkle * 0.23;
	EMISSION = water * 0.14 + vec3(0.70, 0.50, 0.22) * sparkle * 0.18;
	ROUGHNESS = 0.38;
	SPECULAR = 0.36;
}
