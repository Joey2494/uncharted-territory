shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform vec2 wind = vec2(0.35, 0.13);
uniform float shot_time = 0.0;
uniform float darkness = 0.0;
uniform float lantern = 1.0;
uniform float sheet_weight = 1.0;
varying vec3 cloud_position;

void vertex() {
	cloud_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (cloud_position.xz - wind * shot_time) * vec2(0.063, 0.10);
	p += vec2(cloud_position.y * 0.071);
	float cloud = cloud_field(p);
	float edge = 1.0 - smoothstep(0.29, 0.50, length(UV - vec2(0.5)));
	float bank = smoothstep(mix(0.37, 0.27, darkness), 0.73, cloud);
	float glow = exp(-length((cloud_position.xz - vec2(12.0, 4.0)) * 0.036)) * lantern;
	ALBEDO = mix(vec3(0.28, 0.31, 0.34), vec3(0.054, 0.071, 0.096), darkness);
	ALBEDO += vec3(0.20, 0.105, 0.037) * glow;
	ALPHA = bank * edge * sheet_weight * mix(0.56, 0.87, darkness);
}
